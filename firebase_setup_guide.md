# Step 1: Firebase Setup Guide for Push Notifications

To enable Push Notifications when the app is closed, we need Google's **Firebase Cloud Messaging (FCM)** service. Please follow these steps:

## 1. Create Firebase Project

1.  Go to [console.firebase.google.com](https://console.firebase.google.com/).
2.  Click **"Add project"**.
3.  Name it `Keshwani Digital`.
4.  Disable Google Analytics (not needed for now).
5.  Click **Create Project**.

## 2. Register Android App

1.  Click the **Android Icon** (little robot) in the center of the dashboard.
2.  **Android package name**: `com.example.keshwani_digital`
    _(If you changed it, check android/app/build.gradle, but default is usually this)_.
3.  Click **Register app**.

## 3. Download Config File

1.  Click **Download google-services.json**.
2.  **Move this file** into your project folder:
    `d:\keshwani_digital\android\app\google-services.json`

## 4. Notify Me

Once you have placed the file, correct me and say:
"I have added the json file"

Then I will handle all the complex code integration!
