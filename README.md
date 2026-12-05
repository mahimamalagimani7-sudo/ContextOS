# ContextOS – Context Adaptive Mobile Computing

ContextOS is an Android application built with **Flutter**, **Clean Architecture**, **MVVM**, **Riverpod**, **SQLite**, and **Firebase** that continuously senses smartphone telemetry, classifies user and device context in real time, and dynamically enforces power- and etiquette-aware system policies.

## Core Capabilities

1. **Multi-Sensor Data Collection**
   - Battery percentage and charging state (`battery_plus`)
   - 3-axis accelerometer for motion detection (`sensors_plus`)
   - Microphone ambient noise level in dB (`noise_meter`)
   - Network connectivity status: WiFi, Mobile Data, Offline (`connectivity_plus`)
   - Screen brightness (`screen_brightness`)
   - Location GPS enabled/disabled status (`geolocator`)
   - Device activity state, CPU estimate, RAM usage, and active process count via native Android `MethodChannel` (`MainActivity.kt`)
   - Built-in **Simulation Mode** with realistic presets for testing on emulators

2. **Hybrid Context Classification Engine**
   - **Rule-Based Engine**: Priority-ordered composable rules (e.g., `IF Walking AND Noisy Environment AND Battery < 15% THEN Energy Saving Travel Mode`)
   - **ML Classifier (Optional)**: Lightweight on-device Gaussian Naive Bayes posterior classifier over sensor feature vectors, toggleable at runtime

3. **AI Prediction Module (Next-Context Forecasting)**
   - **Lightweight On-Device ML (`TemporalContextPredictor`)**: Combines an online Multinomial Softmax logistic classifier (cyclic time-of-day harmonics, weekday/weekend flags, previous context, and battery/GPS precursors), a Temporal Gaussian Kernel routine detector, and a First-Order Markov transition matrix
   - **Smart Policy Preloading**: Predicts upcoming routines (e.g., 9:00 AM Walking Mode before movement begins), displays predicted context, confidence percentage, and estimated activation time (`AiPredictionCard`), and supports manual approval or auto-apply

4. **Student / College Mode & Emergency Battery Guardian**
   - **College Mode**: Automatically activates on weekday mornings (`8:00 AM–1:00 PM`) while stationary or walking inside a user-defined campus geofence, silencing notifications, enabling Focus Mode, and optimizing battery
   - **Emergency Battery Guardian**: Activates below 10% battery to forecast baseline vs. optimized remaining minutes, display recommended actions, and apply an emergency power-saving plan in one tap

5. **Voice Control Layer & Executive Dashboard**
   - **Speech-to-Text (`speech_to_text`)**: Supports `"Activate Travel Mode"`, `"Enable Focus Mode"`, `"Optimize Battery"`, `"Show Recommendations"`, and `"Activate College Mode"` with live recognition and quick-phrase fallback
   - **Sustainability Green Score (0–100)** & **AI Recommendation Panel**: Tracks battery saved, CPU reduction, background process cuts, efficiency breakdown, daily trend, weekly comparison, per-mode battery savings, and transition frequency

4. **Dynamic Policy Engine**
   - Automatically adjusts sensor polling interval, screen brightness, background sync, network batching, GPS power mode, CPU governor hints, and ringer/DND profile
   - Supports custom user-created and editable policies persisted in SQLite

4. **7 Material 3 Screens (Light & Dark Mode)**
   - **Splash Screen**: Animated boot sequence initializing SQLite, Firebase, and sensor streams
   - **Home Dashboard**: Current composite & atomic contexts, Manual Override switch, Active Policy summary, telemetry cards, and AI Recommendation Panel
   - **Sensor Monitor**: Real-time `fl_chart` waveforms, all 7 sensor channels, and simulation scenario switcher
   - **Context Detection Screen**: Rule vs ML classifier switch, atomic context matrix, rule match breakdown, and SQLite context history logs
   - **Policy Management Screen**: View, toggle, edit, and create adaptive policies
   - **Analytics Screen**: Battery savings, context transitions, screen-on time reduction, resource optimization score, and **Normal Mode vs ContextOS Mode** comparative benchmarks
   - **Settings Screen**: Dark mode, classification engine, sampling rate, Android DND permission shortcut, Firebase sync toggle, and SQLite log management

## Getting Started

1. Ensure Flutter SDK (>= 3.19) and Android Studio / SDK 34 are installed.
2. Fetch dependencies:
   ```bash
   flutter pub get
   ```
3. (Optional) Configure Firebase using [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md). ContextOS runs cleanly in local-only SQLite mode even before Firebase is configured.
4. Run unit tests:
   ```bash
   flutter test
   ```
5. Launch on an Android device or emulator:
   ```bash
   flutter run
   ```

## Documentation
- [Architecture Overview](docs/ARCHITECTURE.md)
- [Firebase Setup Guide](docs/FIREBASE_SETUP.md)
