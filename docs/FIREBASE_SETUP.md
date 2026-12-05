# Firebase Setup Guide for ContextOS

ContextOS integrates **Firebase Core**, **Cloud Firestore**, **Firebase Anonymous Auth**, and **Firebase Analytics** via `lib/data/datasources/firebase_sync_service.dart`.

If `google-services.json` is not yet added, `FirebaseSyncService` automatically catches initialization errors and operates cleanly in **Local-Only SQLite Mode**.

## Steps to Enable Cloud Sync

1. Create a project in the [Firebase Console](https://console.firebase.google.com/).
2. Register an Android app with package name:
   ```text
   com.contextos.app
   ```
3. Download `google-services.json` and place it in:
   ```text
   android/app/google-services.json
   ```
4. Enable the Google Services Gradle plugin by uncommenting these lines:
   - In `android/settings.gradle`:
     ```groovy
     id "com.google.gms.google-services" version "4.4.2" apply false
     ```
   - In `android/app/build.gradle`:
     ```groovy
     id "com.google.gms.google-services"
     ```
5. In the Firebase Console:
   - Enable **Authentication -> Sign-in method -> Anonymous**
   - Create a **Cloud Firestore** database in production or test mode
   - (Recommended) Configure Firestore security rules so each anonymous UID can only read/write `users/{request.auth.uid}/**`:
     ```javascript
     rules_version = '2';
     service cloud.firestore {
       match /databases/{database}/documents {
         match /users/{userId}/{document=**} {
           allow read, write: if request.auth != null && request.auth.uid == userId;
         }
       }
     }
     ```
