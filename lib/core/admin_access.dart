import 'package:firebase_auth/firebase_auth.dart';

const adminEmail = 'lustreashlee@gmail.com';
const adminUid = 'xVnUXS7uiBVGGaNp4PNPRYhk8lO2';

const adminCode = 'ADMIN-0001';

String adminAccountId(String uid) => uid == adminUid ? adminCode : uid;

bool isAdminUser(User? user) =>
    user != null &&
    (user.uid == adminUid ||
        (user.emailVerified && user.email?.toLowerCase() == adminEmail));
