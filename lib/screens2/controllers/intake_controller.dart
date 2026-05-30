import 'dart:io';
import '../../database/in_memory_structures_tmp/memory_osoba.dart';
import '../../database/database_wrapper.dart';
import '../../input/file_manager.dart';
import '../../utils/app_logger.dart';
import '../widgets/memory_restriction_widget.dart';
import '../../shared/safe_change_notifier.dart';

/// Controller for handling intake form business logic
/// Separates business operations from UI concerns
/// Uses ChangeNotifier for reactive state management
class IntakeController extends SafeChangeNotifier {
  // Business logic instances
  final MemoryOmezeniLogic _omezeniLogic = MemoryOmezeniLogic();
  final MemoryLekLogic _lekLogic = MemoryLekLogic();
  final _logger = AppLogger.l;
  
  // Current state
  MemoryOsoba? selectedPerson;
  Directory? zpusobilostFolder;
  List<MemoryOsoba> _availablePersons = [];
  
  // Validation function reference
  bool Function()? _validateParticipantForm;
  
  // Future to track async background loading of participant details
  Future<void>? _loadingFuture;
    /// Initialize the controller
  Future<void> initialize() async {
    // Try to get zpusobilost folder, but don't fail if unavailable
    // (may be null in test environments or when no event is selected)
    try {
      zpusobilostFolder = await FileManager().getZpusobilostFolder();
    } catch (e, st) {
      // Event directory not configured - zpusobilost folder unavailable
      // This is expected in some test scenarios; log for diagnostics
      _logger.d('Zpusobilost folder unavailable: $e', error: e, stackTrace: st);
      zpusobilostFolder = null;
    }
    
    // Fetch available persons for autocomplete
    await _fetchAvailablePersons();
    if (isDisposed) {
      return;
    }
    
    // Start with a new empty person
    if (selectedPerson == null) {
      selectedPerson = MemoryOsoba.basic('', '');
      selectedPerson!.id = -1; // -1 indicates this is a new person
    }
    
    notifyListeners();
  }
  
  /// Fetch available persons from database
  Future<void> _fetchAvailablePersons() async {
    try {
      _availablePersons = await DatabaseWrapper.getDatabase().getParticipantsByCurrentEvent();
      _logger.i('_fetchAvailablePersons: Loaded ${_availablePersons.length} persons');
    } catch (e, st) {
      _logger.e('_fetchAvailablePersons failed', error: e, stackTrace: st);
      _availablePersons = [];
    }
  }
  
  /// Set the validation function
  void setValidationFunction(bool Function()? validate) {
    _validateParticipantForm = validate;
  }
  Future<void> selectPerson(MemoryOsoba person) async {
    selectedPerson = person;
    notifyListeners(); // Immediate: form shows basic data right away

    // Track the async fetch background future to prevent race conditions during saves
    _loadingFuture = _loadPersonDetails(person.id);
    await _loadingFuture;
  }

  Future<void> _loadPersonDetails(int personId) async {
    try {
      await _omezeniLogic.fetchData(personId);
      if (isDisposed) return;
      await _lekLogic.fetchData(personId);
      if (isDisposed) return;
      notifyListeners(); // Second update: restrictions/meds now populated
    } catch (e, st) {
      _logger.e('Failed to load person details in background', error: e, stackTrace: st);
    }
  }
    /// Handle file upload
  void uploadFile(String newFilePath) {
    if (selectedPerson != null) {
      // TODO: Orphaned File Cleanup
      // In production mode, files are copied immediately to the app's folder upon selection.
      // If a user removes the file here (newFilePath is empty), the copied file remains orphaned on disk.
      // We should eventually delete it to save space, but with strict safety checks:
      // 1. Ensure we ONLY delete from our app's specific 'zpusobilost' folder.
      // 2. Be extremely careful in inMemory mode, as the path is the absolute path to the user's original file!
      // (Note: Deleting won't affect other participants because each upload gets a unique timestamped filename).
      selectedPerson!.potvrzeniPath = newFilePath.isEmpty ? null : newFilePath;
      notifyListeners();
    }
  }

  /// Update selected person data (called from form)
  void updatePersonData(MemoryOsoba updatedPerson) {
    selectedPerson = updatedPerson;
    notifyListeners();
  }
  bool _isSaving = false;
  bool get isSaving => _isSaving;

  /// Handle save operation
  Future<bool> saveData(bool markAsArrived) async {
    if (_isSaving) return false;
    _isSaving = true;
    notifyListeners();
    try {
      // Wait for any pending background loading to complete before saving
      if (_loadingFuture != null) {
        await _loadingFuture;
      }
      final validationResult = _validateParticipantForm?.call() ?? false;
      if (!validationResult) {
        AppLogger.l.d('IntakeController: Form validation failed (markAsArrived=$markAsArrived)');
        return false;
      }
      if (selectedPerson != null) {
        final filePath = selectedPerson?.potvrzeniPath;
        if (filePath != null && filePath.isNotEmpty) {
          selectedPerson?.potvrzeniPath = filePath;
        }
        
        // Set arrived status if requested
        if (markAsArrived) {
          selectedPerson!.prisel = true;
        }
        
        final db = DatabaseWrapper.getDatabase();
        bool success = false;
        
        await db.transaction(() async {
          // Distinguish between new and existing persons
          if (selectedPerson!.id == -1) {
            // New person: create first to get real ID, then patch logics before persisting
            final newId = await db.addOsobaAndReturnId(selectedPerson!);
            if (newId == null) {
              throw Exception('Failed to create person in transaction');
            }
            selectedPerson!.id = newId;
            _omezeniLogic.updateParticipantId(newId);
            _lekLogic.updateParticipantId(newId);
            success = true;
          } else {
            // Existing person - use updateParticipant
            final updateResult = await db.updateParticipant(osoba: selectedPerson!);
            success = updateResult > 0;
            if (!success) {
              throw Exception('Failed to update person in transaction');
            }
          }

          await _omezeniLogic.update();
          await _lekLogic.update();
        });
        
        if (isDisposed) {
          return false;
        }
        
        // If successful, automatically reset state for next person
        if (success) {
          await reset();
        }
        
        return success;
      }
      return false;
    } catch (e, st) {
      AppLogger.l.e('IntakeController: saveData failed', error: e, stackTrace: st);
      return false;
    } finally {
      _isSaving = false;
      if (!isDisposed) {
        notifyListeners();
      }
    }
  }

  /// Reset controller state
  Future<void> reset() async {
    // Create a new empty person for the form
    selectedPerson = MemoryOsoba.basic('', '');
    selectedPerson!.id = -1; // -1 indicates this is a new person

    _omezeniLogic.reset();
    _lekLogic.reset();
    _loadingFuture = null;

    // Refresh available persons after reset (await to prevent race conditions)
    try {
      await _fetchAvailablePersons();
    } catch (e, st) {
      // Fetch failed, but continue - availablePersons will be stale but usable
      _logger.w('reset: _fetchAvailablePersons failed', error: e, stackTrace: st);
    }

    if (isDisposed) {
      return;
    }

    notifyListeners();
  }
    // Getters for accessing logic instances and data
  MemoryOmezeniLogic get omezeniLogic => _omezeniLogic;
  MemoryLekLogic get lekLogic => _lekLogic;
  List<MemoryOsoba> get availablePersons => _availablePersons;
  
  // Convenience getters for UI state
  bool get hasSelectedPerson => selectedPerson != null;
  bool get hasValidationFunction => _validateParticipantForm != null;
  bool get hasZpusobilostFolder => zpusobilostFolder != null;
  
  /// Check if there are unsaved changes (basic implementation)
  bool get hasUnsavedChanges => 
    selectedPerson != null && 
    (selectedPerson!.jmeno.isNotEmpty || selectedPerson!.prijmeni.isNotEmpty);
  
  /// Get display name for selected person
  String get selectedPersonDisplayName {
    if (selectedPerson == null) return '';
    return '${selectedPerson!.jmeno} ${selectedPerson!.prijmeni}';
  }
  
  /// Check if current person is new (not yet saved)
  bool get isNewPerson => selectedPerson?.id == -1;
  
  @override
  void dispose() {
    // Clean up any resources if needed
    super.dispose();
  }
}
