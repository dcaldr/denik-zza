import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import '../../input/file_manager.dart';
import 'file_viewer_screen_widget.dart';
import '../../utils/file_exceptions.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';

class FileViewerLogic extends StatefulWidget {
  final Function(String) onFileUploaded;

  const FileViewerLogic({super.key, required this.onFileUploaded});

  @override
  State<FileViewerLogic> createState() => _FileViewerLogicState();
}

class _FileViewerLogicState extends State<FileViewerLogic> {
  String? _filePath;

  Future<void> _pickFile() async {
    try {
      final file = await SystemInterface.instance.pickSingleFile();

      if (file != null) {
        final fileBytes = await file.readAsBytes();
        try {
          final newFileName = await FileManager().copyBytesToEventFolder(
            fileBytes,
            file.name,
            'zpusobilosti',
          );
          final newFilePath = FileManager()
                  .resolveEventFilePath('zpusobilosti', newFileName) ??
              newFileName;
          if (!mounted) {
            return;
          }
          setState(() {
            _filePath = newFilePath;
          });
          widget.onFileUploaded(newFileName);
        } on FileTooLargeException catch (e, st) {
          AppLogger.l.w('Selected file too large', error: e, stackTrace: st);
          if (!mounted) return;
          final mb = (ZzaAppConfig.zpusobilostMaxUploadBytes / (1024 * 1024)).toStringAsFixed(0);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Soubor je příliš velký — max $mb MB')),
          );
        } on FileOperationException catch (e, st) {
          AppLogger.l.w('Uploading selected file failed', error: e, stackTrace: st);
          if (!mounted) return;
          if (e.message.toLowerCase().contains('file too large')) {
            final mb = (ZzaAppConfig.zpusobilostMaxUploadBytes / (1024 * 1024)).toStringAsFixed(0);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Soubor je příliš velký — max $mb MB')),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Nepodařilo se nahrát soubor. Zkuste to znovu.')),
            );
          }
        }
      }
    } catch (e, st) {
      AppLogger.l.w('File picker flow failed', error: e, stackTrace: st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nepodařilo se nahrát soubor. Zkuste to znovu.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _filePath != null && _filePath!.isNotEmpty
        ? FileViewerScreen(
            initialFilePath: _filePath!,
            onReset: () {
              setState(() {
                _filePath = null;
              });
              widget.onFileUploaded('');
            },
          )
        : LayoutBuilder(
            builder: (context, constraints) {
              // If height is too small, show a simplified version
              if (constraints.maxHeight < 60) {
                return Center(
                  child: Text(
                    'Žádný soubor',
                    style: Theme.of(context).textTheme.labelSmall,
                    textAlign: TextAlign.center,
                  ),
                );
              }

              // For normal heights, wrap in SingleChildScrollView to prevent overflow
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('soubor nenalezen.'),
                        const SizedBox(height: AppSpacing.s),
                        FilledButton(
                          key: const Key('FileViewerLogic_uploadButton'),
                          onPressed: _pickFile,
                          child: const Text('nahrát soubor'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
  }
}
