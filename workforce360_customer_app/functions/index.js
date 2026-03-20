/**
 * Import function triggers from their respective submodules:
 *
 * const {onCall} = require("firebase-functions/v2/https");
 * const {onDocumentWritten} = require("firebase-functions/v2/firestore");
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

const {setGlobalOptions} = require("firebase-functions");
const {onCall} = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");

// Initialize Firebase Admin SDK if not already initialized
if (!admin.apps.length) {
  admin.initializeApp();
}

setGlobalOptions({maxInstances: 10});

// Cloud Function to send push notifications via FCM
exports.sendPushNotification = onCall(async (request) => {
  const {token, title, body} = request.data;

  if (!token || !title || !body) {
    throw new Error("Missing required parameters: token, title, body");
  }

  try {
    const message = {
      notification: {title, body},
      token,
    };

    const response = await admin.messaging().send(message);
    logger.info("Notification sent", {messageId: response});
    return {success: true, messageId: response};
  } catch (error) {
    logger.error("Send notification error", error);
    throw new Error(`Failed to send: ${error.message}`);
  }
});

// Migrate FCM tokens from users to companies_users
exports.migrateEmployerFCMTokens = onCall(async (request) => {
  const {companyId} = request.data;

  try {
    let migratedCount = 0;
    let skippedCount = 0;

    if (companyId) {
      // Migrate single company
      const db = admin.firestore();
      const companyRef = db.collection("companies_users").doc(companyId);
      const companyDoc = await companyRef.get();

      if (!companyDoc.exists) {
        throw new Error(`Company ${companyId} not found`);
      }

      const userId = companyDoc.data().userId;
      const userDoc = await db.collection("users").doc(userId).get();

      if (userDoc.exists && userDoc.data().fcmToken) {
        const fcmToken = userDoc.data().fcmToken;
        await companyRef.update({fcmToken});
        logger.info(`Migrated token for ${companyId}`);
        migratedCount = 1;
      } else {
        logger.warn(`No token found for ${userId}`);
        skippedCount = 1;
      }
    } else {
      // Migrate all companies
      const db = admin.firestore();
      const companiesSnapshot = await db
          .collection("companies_users")
          .get();

      const total = companiesSnapshot.docs.length;
      logger.info(`Starting migration for ${total} companies`);

      const batchUpdates = [];

      // eslint-disable-next-line no-restricted-syntax
      for (const companyDoc of companiesSnapshot.docs) {
        const data = companyDoc.data();
        const userId = data.userId;

        if (!userId) {
          logger.warn(`Company ${companyDoc.id} missing userId`);
          skippedCount += 1;
          // eslint-disable-next-line no-continue
          continue;
        }

        try {
          const userDoc = await db
              .collection("users")
              .doc(userId)
              .get();

          if (userDoc.exists && userDoc.data().fcmToken) {
            const fcmToken = userDoc.data().fcmToken;
            batchUpdates.push({
              ref: companyDoc.ref,
              data: {fcmToken},
            });
            logger.info(`Found token for ${companyDoc.id}`);
            migratedCount += 1;
          } else {
            logger.warn(`No token for ${userId}`);
            skippedCount += 1;
          }
        } catch (e) {
          logger.error(`Error for ${companyDoc.id}`, e);
          skippedCount += 1;
        }
      }

      // Execute batch updates
      const batch = db.batch();
      // eslint-disable-next-line no-restricted-syntax
      for (const update of batchUpdates) {
        batch.update(update.ref, update.data);
      }
      await batch.commit();

      logger.info(`Migration: ${migratedCount} migrated, ${skippedCount} skip`);
    }

    return {
      success: true,
      migratedCount,
      skippedCount,
    };
  } catch (error) {
    logger.error("Migration error", error);
    throw new Error(`Migration failed: ${error.message}`);
  }
});

