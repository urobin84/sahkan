# Sahkan - Digital Signature App

Sahkan is a Flutter-based mobile application designed to simplify the process of digitally signing PDF documents. Users can add their signature by drawing it or uploading an image, and then apply it to any PDF file from their device.

## Features

- **PDF Signing**: Select a PDF file from your device and place your digital signature on it.
- **Multiple Signature Methods**:
  - **Draw Signature**: A dedicated signature pad to draw your signature with your finger or a stylus.
  - **Upload Signature**: Import a signature from an image file (`.png`, `.jpg`) on your device.
- **File Management**:
  - View a list of all your signed documents in a clean card layout.
  - Open and preview signed PDFs directly within the app.
  - Share your signed documents with others.
  - Delete signed files you no longer need with a confirmation dialog.
- **Signature Preview**: See a preview of your current signature in the settings screen.

## Project Structure

This project follows a feature-first directory structure to keep the code organized, scalable, and easy to maintain.

```
sahkan/
├── lib/
│   ├── features/
│   │   ├── files/              # Manages the list of signed files
│   │   │   └── presentation/
│   │   │       ├── file_list_screen.dart
│   │   │       └── files_provider.dart
│   │   │
│   │   ├── home/               # The main home screen
│   │   │   └── presentation/
│   │   │       └── home_screen.dart
│   │   │
│   │   ├── settings/           # Manages user signature settings
│   │   │   └── presentation/
│   │   │       ├── settings_screen.dart
│   │   │       └── signature_pad_screen.dart
│   │   │
│   │   └── signer/             # Handles the PDF signing process
│   │       ├── presentation/
│   │       │   ├── signer_screen.dart
│   │       │   └── signature_provider.dart
│   │       └── services/
│   │           └── pdf_service.dart
│   │
│   └── main.dart               # Main application entry point
│
├── android/
├── ios/
├── windows/
├── linux/
└── pubspec.yaml
```

### Key Directories in `lib/`

- **`features/`**: Contains all the distinct features of the application. Each feature is a self-contained module with its own presentation (UI) and business logic (Riverpod providers).
  - **`presentation/`**: Holds the widgets (screens) and state management logic for the feature.
  - **`services/`**: Contains business logic that is not directly tied to the UI, such as the PDF manipulation service.
- **`main.dart`**: The entry point of the Flutter application. It initializes the app and sets up the root widget, including the `ProviderScope` for Riverpod state management.

---

_This README provides an overview of the Sahkan application._
