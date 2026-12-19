# Myanmar Font Bundling (Optional)

By default, the Flutter workstation configures a Burmese-friendly
`fontFamilyFallback` chain (`Noto Sans Myanmar`, `Myanmar Text`, `Padauk`,
`Pyidaungsu`, `Myanmar Sangam MN`) so Burmese text renders properly on
Windows, macOS, Linux, and browsers without bundling large binary assets.

For offline/air-gapped competition demos on machines without a Myanmar font
installed:

1. Download `NotoSansMyanmar-Regular.ttf` and `NotoSansMyanmar-Medium.ttf`.
2. Place them in this directory (`frontend/assets/fonts/`).
3. Uncomment a `fonts:` section in `frontend/pubspec.yaml`:

```yaml
flutter:
  uses-material-design: true
  fonts:
    - family: Noto Sans Myanmar
      fonts:
        - asset: assets/fonts/NotoSansMyanmar-Regular.ttf
        - asset: assets/fonts/NotoSansMyanmar-Medium.ttf
          weight: 500
```
