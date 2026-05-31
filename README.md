# Student Card Maker

A simple Flutter app for creating and saving student card PDFs.

## What you can do

- Pick a front image and a back image
- Use the standard student card size: **3.375" × 2.125"**
- Choose **Tall** or **Wide** for each side
- Remove a selected image with the close button
- Generate a PDF and save it on the device
- Open or delete saved cards later

## How to use the app

1. Open the app.
2. Tap the front card area and choose an image.
3. Tap the back card area and choose another image.
4. Pick **Tall** or **Wide** for each side if needed.
5. If you want to clear an image, tap the close button on that preview.
6. Tap **Generate & Save PDF**.
7. Open **Saved Cards** anytime to view old PDFs.

## Default card style

The app uses **Wide / Landscape** by default.

The standard size is the same for both styles:

- **3.375" × 2.125"**

## Saved cards

- Saved PDFs are stored in the phone's storage on Android.
- On other platforms, the app uses its normal app storage.
- The files stay available after you close the app.
- If you delete a saved card, the PDF file is removed too.

## Run the app

```powershell
flutter pub get
flutter run
```
