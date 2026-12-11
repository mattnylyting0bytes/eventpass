rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function isAdmin() {
      return request.auth != null
        && exists(/databases/$(database)/documents/admins/$(request.auth.uid));
    }

    function validEvent(d) {
      return d.keys().hasOnly(['name', 'lat', 'lng', 'radiusMeters', 'startsAt', 'endsAt'])
        && d.keys().hasAll(['name', 'lat', 'lng', 'radiusMeters', 'startsAt', 'endsAt'])
        && d.name is string
        && d.name.trim().size() > 0
        && d.name.size() <= 100
        && d.lat is number
        && d.lat >= -90 && d.lat <= 90
        && d.lng is number
        && d.lng >= -180 && d.lng <= 180
        && d.radiusMeters is number
        && d.radiusMeters > 0 && d.radiusMeters <= 5000
        && d.startsAt is timestamp
        && d.endsAt is timestamp
        && d.endsAt > d.startsAt;
    }

    function tokenIsFresh(eventId, token) {
      let qr = get(/databases/$(database)/documents/qrTokens/$(eventId)).data;
      return request.time < qr.rotatedAt + duration.value(25, 's')
        && (token == qr.current || ('previous' in qr && token == qr.previous));
    }

    match /admins/{uid} {
      allow get: if request.auth != null && request.auth.uid == uid;
      allow list, write: if false;
    }

    match /events/{eventId} {
      allow read: if request.auth != null;
      allow create, update: if isAdmin() && validEvent(request.resource.data);
      allow delete: if false;
    }

    match /attendance/{docId} {
      allow get: if request.auth != null
        && docId.matches('.*_' + request.auth.uid);

      allow list: if isAdmin()
        || (request.auth != null && resource.data.studentId == request.auth.uid);

      allow create: if request.auth != null
        && request.resource.data.keys().hasOnly(['eventId', 'studentId', 'checkedInAt', 'qrToken', 'studentEmail'])
        && request.resource.data.keys().hasAll(['eventId', 'studentId', 'checkedInAt', 'qrToken'])
        && request.resource.data.studentId == request.auth.uid
        && docId == request.resource.data.eventId + '_' + request.auth.uid
        && request.resource.data.checkedInAt is timestamp
        && request.resource.data.qrToken is string
        && (!('studentEmail' in request.resource.data)
            || (request.resource.data.studentEmail is string
                && 'email' in request.auth.token
                && request.resource.data.studentEmail.lower() == request.auth.token.email.lower()))
        && get(/databases/$(database)/documents/events/$(request.resource.data.eventId)).data.startsAt <= request.time
        && get(/databases/$(database)/documents/events/$(request.resource.data.eventId)).data.endsAt >= request.time
        && tokenIsFresh(request.resource.data.eventId, request.resource.data.qrToken);

      allow update, delete: if false;
    }

    match /qrTokens/{eventId} {
      allow get: if isAdmin();
      allow list, delete: if false;
      allow create, update: if isAdmin()
        && request.resource.data.keys().hasOnly(['current', 'previous', 'rotatedAt'])
        && request.resource.data.current is string
        && request.resource.data.current.size() == 22
        && request.resource.data.rotatedAt == request.time
        && (!('previous' in request.resource.data)
            || (request.resource.data.previous is string
                && request.resource.data.previous.size() == 22));
    }
  }
}