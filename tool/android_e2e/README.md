# Android E2E Runner

The Jurassic Park Android workflow uses real fixture files without adding them to the production Flutter asset bundle.

Run from the repository root with one connected emulator:

```powershell
powershell -ExecutionPolicy Bypass -File tool/android_e2e/run_jursky_park.ps1
```

When multiple devices are connected, pass the device id:

```powershell
powershell -ExecutionPolicy Bypass -File tool/android_e2e/run_jursky_park.ps1 -DeviceId emulator-5554
```

The runner validates every fixture, stages it in the app sandbox, verifies SHA-256 hashes, runs the integration test, and removes the staged files afterward. It fails before Flutter starts when the emulator or any fixture is unavailable.
