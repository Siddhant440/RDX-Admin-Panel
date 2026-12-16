// // import 'dart:async';

// // import 'package:cloud_firestore/cloud_firestore.dart';

// // import '../models/customer_notification_model.dart';

// // class NotificationInboxService {
// //   NotificationInboxService({FirebaseFirestore? firestore})
// //       : _firestore = firestore ?? FirebaseFirestore.instance;

// //   final FirebaseFirestore _firestore;

// //   Stream<List<CustomerNotification>> watchCustomerNotifications() {
// //     final notifications = _firestore.collection('notifications');
// //     final adminBroadcasts = notifications
// //         .where('source', isEqualTo: 'admin')
// //         .where('audience', isEqualTo: 'allApp')
// //         .where('category', isEqualTo: 'broadcast')
// //         .where('delivery_status', isEqualTo: 'sent')
// //         .orderBy('created_at', descending: true)
// //         .limit(100)
// //         .snapshots();
// //     final automaticMessages = notifications
// //         .where('source', isEqualTo: 'automatic')
// //         .where('audience', isEqualTo: 'allApp')
// //         .where('delivery_status', isEqualTo: 'sent')
// //         .orderBy('created_at', descending: true)
// //         .limit(100)
// //         .snapshots();

// //     late final StreamController<List<CustomerNotification>> controller;
// //     StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? adminSubscription;
// //     StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
// //         automaticSubscription;
// //     QuerySnapshot<Map<String, dynamic>>? adminSnapshot;
// //     QuerySnapshot<Map<String, dynamic>>? automaticSnapshot;

// //     void emitNotifications() {
// //       if (adminSnapshot == null || automaticSnapshot == null) return;

// //       final result = [
// //         ...adminSnapshot!.docs,
// //         ...automaticSnapshot!.docs,
// //       ].map(CustomerNotification.fromFirestore).toList()
// //         ..sort((a, b) {
// //           final aCreatedAt = a.createdAt;
// //           final bCreatedAt = b.createdAt;
// //           if (aCreatedAt == null) return bCreatedAt == null ? 0 : 1;
// //           if (bCreatedAt == null) return -1;
// //           return bCreatedAt.compareTo(aCreatedAt);
// //         });
// //       controller.add(result.take(100).toList(growable: false));
// //     }

// //     controller = StreamController<List<CustomerNotification>>(
// //       onListen: () {
// //         adminSubscription = adminBroadcasts.listen(
// //           (snapshot) {
// //             adminSnapshot = snapshot;
// //             emitNotifications();
// //           },
// //           onError: controller.addError,
// //         );
// //         automaticSubscription = automaticMessages.listen(
// //           (snapshot) {
// //             automaticSnapshot = snapshot;
// //             emitNotifications();
// //           },
// //           onError: controller.addError,
// //         );
// //       },
// //       onCancel: () async {
// //         await adminSubscription?.cancel();
// //         await automaticSubscription?.cancel();
// //       },
// //     );

// //     return controller.stream;
// //   }
// // }

// import 'dart:async';

// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_auth/firebase_auth.dart';

// import '../models/customer_notification_model.dart';

// class NotificationInboxService {
//   NotificationInboxService({
//     FirebaseFirestore? firestore,
//     FirebaseAuth? auth,
//   })  : _firestore = firestore ?? FirebaseFirestore.instance,
//         _auth = auth ?? FirebaseAuth.instance;

//   final FirebaseFirestore _firestore;
//   final FirebaseAuth _auth;

//   Stream<List<CustomerNotification>> watchCustomerNotifications() {
//     // Wait until auth is ready. Opening the app from a push notification
//     // often hits this screen while Firebase Auth is still restoring the user.
//     // Starting the Firestore queries before then produces a permission-denied
//     // error (rules require request.auth != null) and leaves the UI stuck.
//     return _auth.authStateChanges().asyncExpand((user) {
//       if (user == null) {
//         return Stream<List<CustomerNotification>>.value(const []);
//       }
//       return _watchWhileSignedIn();
//     });
//   }

//   Stream<List<CustomerNotification>> _watchWhileSignedIn() {
//     final notifications = _firestore.collection('notifications');

//     final adminBroadcasts = notifications
//         .where('source', isEqualTo: 'admin')
//         .where('audience', isEqualTo: 'allApp')
//         .where('category', isEqualTo: 'broadcast')
//         .where('delivery_status', isEqualTo: 'sent')
//         .orderBy('created_at', descending: true)
//         .limit(100)
//         .snapshots();

//     final automaticMessages = notifications
//         .where('source', isEqualTo: 'automatic')
//         .where('audience', isEqualTo: 'allApp')
//         .where('delivery_status', isEqualTo: 'sent')
//         .orderBy('created_at', descending: true)
//         .limit(100)
//         .snapshots();

//     late final StreamController<List<CustomerNotification>> controller;
//     StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? adminSubscription;
//     StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
//         automaticSubscription;
//     QuerySnapshot<Map<String, dynamic>>? adminSnapshot;
//     QuerySnapshot<Map<String, dynamic>>? automaticSnapshot;
//     Object? adminError;
//     Object? automaticError;

//     void emitNotifications() {
//       // Prefer showing whatever we already have instead of hard-failing the
//       // whole inbox when only one of the two queries fails.
//       if (adminSnapshot == null && automaticSnapshot == null) {
//         if (adminError != null && automaticError != null) {
//           controller.addError(adminError!);
//         }
//         return;
//       }

//       final docs = <QueryDocumentSnapshot<Map<String, dynamic>>>[
//         if (adminSnapshot != null) ...adminSnapshot!.docs,
//         if (automaticSnapshot != null) ...automaticSnapshot!.docs,
//       ];

//       final result = docs
//           .map((doc) {
//             try {
//               return CustomerNotification.fromFirestore(doc);
//             } catch (_) {
//               // Skip malformed documents so one bad row cannot break the list.
//               return null;
//             }
//           })
//           .whereType<CustomerNotification>()
//           .toList()
//         ..sort((a, b) {
//           final aCreatedAt = a.createdAt;
//           final bCreatedAt = b.createdAt;
//           if (aCreatedAt == null) return bCreatedAt == null ? 0 : 1;
//           if (bCreatedAt == null) return -1;
//           return bCreatedAt.compareTo(aCreatedAt);
//         });

//       controller.add(result.take(100).toList(growable: false));
//     }

//     controller = StreamController<List<CustomerNotification>>(
//       onListen: () {
//         adminSubscription = adminBroadcasts.listen(
//           (snapshot) {
//             adminError = null;
//             adminSnapshot = snapshot;
//             emitNotifications();
//           },
//           onError: (Object error, StackTrace stackTrace) {
//             adminError = error;
//             // Keep any data we already have from the other query.
//             if (automaticSnapshot != null) {
//               emitNotifications();
//             } else if (automaticError != null) {
//               controller.addError(error, stackTrace);
//             }
//           },
//         );
//         automaticSubscription = automaticMessages.listen(
//           (snapshot) {
//             automaticError = null;
//             automaticSnapshot = snapshot;
//             emitNotifications();
//           },
//           onError: (Object error, StackTrace stackTrace) {
//             automaticError = error;
//             if (adminSnapshot != null) {
//               emitNotifications();
//             } else if (adminError != null) {
//               controller.addError(error, stackTrace);
//             }
//           },
//         );
//       },
//       onCancel: () async {
//         await adminSubscription?.cancel();
//         await automaticSubscription?.cancel();
//       },
//     );

//     return controller.stream;
//   }
// }

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/errors/error_handler.dart';
import '../models/customer_notification_model.dart';
import '../models/menu_item_model.dart';

class NotificationInboxService {
  NotificationInboxService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  /// Live list of customer-visible broadcasts and user-owned notifications.
  ///
  /// Resilient to the race where the notifications screen is opened before
  /// Firebase Auth has restored the current user (especially when launched
  /// from a push notification). Individual query failures do not hide the
  /// notifications returned by the remaining sources.
  Stream<List<CustomerNotification>> watchCustomerNotifications() {
    late StreamController<List<CustomerNotification>> controller;
    StreamSubscription<User?>? authSubscription;
    StreamSubscription<List<CustomerNotification>>? dataSubscription;
    var dataGeneration = 0;

    void startListeningToData() {
      final generation = ++dataGeneration;
      dataSubscription?.cancel();
      dataSubscription = null;

      final user = _auth.currentUser;
      if (user == null) {
        // Auth not ready yet (or signed out). Emit empty so the UI shows the
        // empty / loading state instead of a permanent error.
        if (!controller.isClosed) {
          controller.add(const []);
        }
        return;
      }

      dataSubscription = _combinedQueryStream(user.uid).listen(
        (list) {
          if (generation == dataGeneration && !controller.isClosed) {
            controller.add(list);
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (generation != dataGeneration || controller.isClosed) return;
          ErrorHandler.handle(
            error,
            stackTrace: stackTrace,
            context: 'Notification inbox',
            operation: 'listen to notification queries',
          );
          if (!controller.isClosed) controller.addError(error, stackTrace);
        },
      );
    }

    controller = StreamController<List<CustomerNotification>>(
      onListen: () {
        // Immediately try with the current user (if any).
        startListeningToData();

        // Restart whenever auth state changes (sign-in, restore, sign-out).
        authSubscription = _auth.authStateChanges().listen(
          (_) => startListeningToData(),
          onError: (Object error, StackTrace stackTrace) {
            ErrorHandler.handle(
              error,
              stackTrace: stackTrace,
              context: 'Notification inbox',
              operation: 'listen to authentication state',
            );
            if (!controller.isClosed) controller.addError(error, stackTrace);
          },
        );
      },
      onCancel: () async {
        await authSubscription?.cancel();
        await dataSubscription?.cancel();
      },
    );

    return controller.stream;
  }

  /// Combines public notifications with notifications owned by this user.
  Stream<List<CustomerNotification>> _combinedQueryStream(String userId) {
    final notifications = _firestore.collection('notifications');

    final adminBroadcasts = notifications
        .where('source', isEqualTo: 'admin')
        .where('audience', isEqualTo: 'allApp')
        .where('category', isEqualTo: 'broadcast')
        .where('delivery_status', isEqualTo: 'sent')
        .orderBy('created_at', descending: true)
        .limit(100)
        .snapshots();

    final automaticMessages = notifications
        .where('source', isEqualTo: 'automatic')
        .where('audience', isEqualTo: 'allApp')
        .where('category', whereIn: const ['menu', 'coupon', 'offer'])
        .where('delivery_status', isEqualTo: 'sent')
        .orderBy('created_at', descending: true)
        .limit(100)
        .snapshots();

    final personalMessages = notifications
        .where('source', isEqualTo: 'automatic')
        .where('audience', isEqualTo: 'user')
        .where('user_id', isEqualTo: userId)
        .orderBy('created_at', descending: true)
        .limit(100)
        .snapshots();

    late final StreamController<List<CustomerNotification>> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? adminSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? automaticSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? personalSub;

    QuerySnapshot<Map<String, dynamic>>? adminSnapshot;
    QuerySnapshot<Map<String, dynamic>>? personalSnapshot;
    List<QueryDocumentSnapshot<Map<String, dynamic>>>? automaticDocs;
    Object? adminError;
    Object? automaticError;
    Object? personalError;
    var automaticGeneration = 0;

    void emit() {
      if (controller.isClosed) return;

      final docs = <QueryDocumentSnapshot<Map<String, dynamic>>>[
        if (adminSnapshot != null) ...adminSnapshot!.docs,
        if (automaticDocs != null) ...automaticDocs!,
        if (personalSnapshot != null) ...personalSnapshot!.docs,
      ];

      final list = <CustomerNotification>[];
      for (final doc in docs) {
        try {
          list.add(CustomerNotification.fromFirestore(doc));
        } catch (error, stackTrace) {
          // Skip any document that cannot be parsed so one bad row cannot
          // break the entire inbox.
          ErrorHandler.handle(
            error,
            stackTrace: stackTrace,
            context: 'Notification inbox',
            operation: 'parse notification document',
          );
        }
      }

      list.sort((a, b) {
        final aCreatedAt = a.createdAt;
        final bCreatedAt = b.createdAt;
        if (aCreatedAt == null) return bCreatedAt == null ? 0 : 1;
        if (bCreatedAt == null) return -1;
        return bCreatedAt.compareTo(aCreatedAt);
      });

      controller.add(list.take(100).toList(growable: false));
    }

    Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
        filterAutomaticMessages(
      QuerySnapshot<Map<String, dynamic>> snapshot,
    ) async {
      final menuNotifications = snapshot.docs.where(
        (doc) => doc.data()['category'] == 'menu',
      );
      final itemIds = menuNotifications
          .map((doc) => doc.data()['source_id'])
          .whereType<String>()
          .map((id) => id.trim())
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
      final newItemIds = <String>{};

      for (var start = 0; start < itemIds.length; start += 30) {
        final itemSnapshot = await _firestore
            .collection('menu_items')
            .where(
              FieldPath.documentId,
              whereIn: itemIds.skip(start).take(30).toList(),
            )
            .get();
        for (final item in itemSnapshot.docs) {
          if (MenuItemModel.fromFirestore(item).isTaggedNew) {
            newItemIds.add(item.id);
          }
        }
      }

      return snapshot.docs.where((doc) {
        if (doc.data()['category'] != 'menu') return true;
        final itemId = doc.data()['source_id'];
        return itemId is String && newItemIds.contains(itemId.trim());
      }).toList(growable: false);
    }

    void handleAutomaticError(
      Object error,
      StackTrace stackTrace, {
      bool hasPartialData = false,
    }) {
      automaticError = error;
      ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'Notification inbox',
        operation: 'load automatic notifications',
      );
      if (hasPartialData || adminSnapshot != null) {
        emit();
      } else if (personalSnapshot != null) {
        emit();
      } else if (adminError != null &&
          personalError != null &&
          !controller.isClosed) {
        controller.addError(error, stackTrace);
      }
    }

    controller = StreamController<List<CustomerNotification>>(
      onListen: () {
        adminSub = adminBroadcasts.listen(
          (snapshot) {
            adminSnapshot = snapshot;
            adminError = null;
            emit();
          },
          onError: (Object error, StackTrace stackTrace) {
            adminError = error;
            ErrorHandler.handle(
              error,
              stackTrace: stackTrace,
              context: 'Notification inbox',
              operation: 'load admin broadcasts',
            );
            if (automaticDocs != null) {
              emit();
            } else if (personalSnapshot != null) {
              emit();
            } else if (automaticError != null &&
                personalError != null &&
                !controller.isClosed) {
              controller.addError(error, stackTrace);
            }
          },
        );

        automaticSub = automaticMessages.listen(
          (snapshot) {
            final generation = ++automaticGeneration;
            filterAutomaticMessages(snapshot).then(
              (filtered) {
                if (generation != automaticGeneration || controller.isClosed) {
                  return;
                }
                automaticDocs = filtered;
                automaticError = null;
                emit();
              },
              onError: (Object error, StackTrace stackTrace) {
                if (generation != automaticGeneration || controller.isClosed) {
                  return;
                }
                automaticDocs = snapshot.docs
                    .where((doc) => doc.data()['category'] != 'menu')
                    .toList(growable: false);
                handleAutomaticError(
                  error,
                  stackTrace,
                  hasPartialData: true,
                );
              },
            );
          },
          onError: (Object error, StackTrace stackTrace) {
            handleAutomaticError(error, stackTrace);
          },
        );

        personalSub = personalMessages.listen(
          (snapshot) {
            personalSnapshot = snapshot;
            personalError = null;
            emit();
          },
          onError: (Object error, StackTrace stackTrace) {
            personalError = error;
            ErrorHandler.handle(
              error,
              stackTrace: stackTrace,
              context: 'Notification inbox',
              operation: 'load personal notifications',
            );
            if (adminSnapshot != null || automaticDocs != null) {
              emit();
            } else if (adminError != null &&
                automaticError != null &&
                !controller.isClosed) {
              controller.addError(error, stackTrace);
            }
          },
        );
      },
      onCancel: () async {
        await adminSub?.cancel();
        await automaticSub?.cancel();
        await personalSub?.cancel();
      },
    );

    return controller.stream;
  }
}
