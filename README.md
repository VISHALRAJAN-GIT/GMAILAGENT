# Gmail AI Agent 🤖📧

A production-ready, AI-powered Gmail assistant built with Flutter Web.

## ✨ Features
- 📬 Read Unread Mails
- ✍️ AI-Enhanced Draft Mail (powered by Groq Cloud AI)
- ⏰ Scheduled Mail Sending
- 📝 Summarize Mails
- 🗂️ Session Activity History
- 🧠 Email Address Memory & Suggestions
- 🔐 Persistent Google OAuth2 Login (no re-login on refresh)

## 🚀 Deploy to Render.com (Free)

### Prerequisites
1. A GitHub account
2. A Google Cloud Project with Gmail API + OAuth credentials
3. A free Groq API key from [console.groq.com](https://console.groq.com) (for AI email generation)

### Steps

1. **Fork/Push** this repo to your GitHub account.

2. Go to [render.com](https://render.com) → **New Static Site**

3. Connect GitHub → Select this repo

4. Use these settings:
   | Field | Value |
   |---|---|
   | Build Command | `bash build_render.sh` |  
   | Publish Directory | `build/web` |

5. Deploy! 🎉

### 🔑 Google OAuth Setup (Required)
After deploying, add your Render URL to Google Cloud Console:
- Go to **APIs & Services → Credentials → OAuth 2.0 Client ID**
- Add `https://your-app.onrender.com` to **Authorized JavaScript Origins**

### 🤖 Enable Real AI (Recommended)
Replace the `gsk_placeholder` in `lib/popup_panel.dart` with your free [Groq API key](https://console.groq.com):
```dart
const groqApiKey = 'gsk_YOUR_REAL_KEY_HERE';
```

## 🛠️ Local Development

```bash
flutter pub get
flutter run -d chrome --web-port 5555
```

## 📁 Project Structure
```
lib/
├── main.dart               # App entry, API constants
├── popup_panel.dart        # Core AI agent UI & logic
├── gmail_service.dart      # Gmail API & OAuth
├── floating_icon.dart      # Floating action button icon
└── windows_floating.dart   # Window/overlay manager
```

---
Built with Flutter + Gmail API + Groq AI
