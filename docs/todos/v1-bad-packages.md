# Problem [RESOLVED]
> **Status:** ✅ **Vyřešeno.** Balíčky byly úspěšně aktualizovány v commitu `cc5e0c5` (`feat: package upgrade and fixing now depricated methods (also slight ref)`).

Both packages have been upgraded in `pubspec.yaml`:
- `file_picker: ^12.3.0` (removes explicit legacy KGP usage and adapts to `PlatformFile` / `List<PlatformFile>` APIs across `SystemInterface`, `FileViewerLogic`, and test doubles)
- `package_info_plus: ^10.2.1` (supports built-in Kotlin)

Breaking API changes were fully resolved across production code and test mocks/doubles in commit `cc5e0c5`. Legacy warning and dependency constraint conflicts are resolved.