import 'dart:io';

import 'package:flutter/material.dart';
import '../../input/file_manager.dart';
import 'file_viewer_screen_widget.dart';
import '../../utils/file_exceptions.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/services/system/system_interface.dart';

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
      final result = await SystemInterface.instance.pickFiles();

      if (result != null && result.files.single.path != null) {
        final pickedFile = File(result.files.single.path!);
        if (!mounted) {
          return;
        }
        setState(() {
          _filePath = pickedFile.path;
        });
        try {
          final newFilePath = await FileManager().putZpusobilost(pickedFile);
          if (!mounted) {
            return;
          }
          widget.onFileUploaded(newFilePath);
        } on FileOperationException catch (e, st) {
          AppLogger.l.w('Uploading selected file failed', error: e, stackTrace: st);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Nepodařilo se nahrát soubor. Zkuste to znovu.')),
          );
          return;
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
                return const Center(
                  child: Text(
                    'no file',
                    style: TextStyle(fontSize: 10),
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
                        const SizedBox(height: 8),
                        ElevatedButton(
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
