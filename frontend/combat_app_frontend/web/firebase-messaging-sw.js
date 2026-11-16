// Service worker for web push (background notifications).
// Fill the 4 values below from Firebase Console > Project settings >
// Your apps > Web app (the web config is public, not a secret).
importScripts('https://www.gstatic.com/firebasejs/10.12.2/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.12.2/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'REPLACE_API_KEY',
  appId: 'REPLACE_APP_ID',
  messagingSenderId: 'REPLACE_SENDER_ID',
  projectId: 'REPLACE_PROJECT_ID',
});

// Having a messaging instance is enough: the SDK shows the notification
// block sent by the backend while the page is in the background.
firebase.messaging();
