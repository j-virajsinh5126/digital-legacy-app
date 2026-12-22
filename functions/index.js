const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

initializeApp();
const db = getFirestore();

exports.reviewDeathRequest = onCall({ region: 'us-central1' }, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Please sign in to review requests.');
  }
  if (request.auth.token.admin !== true) {
    throw new HttpsError('permission-denied', 'Administrator permission is required.');
  }

  const { ownerId, requestId, decision } = request.data || {};
  if (typeof ownerId !== 'string' || !ownerId.trim() ||
      typeof requestId !== 'string' || !requestId.trim() ||
      !['approved', 'rejected'].includes(decision)) {
    throw new HttpsError('invalid-argument', 'A valid ownerId, requestId, and decision are required.');
  }

  const requestRef = db.collection('users').doc(ownerId)
    .collection('deathRequests').doc(requestId);

  await db.runTransaction(async (transaction) => {
    const requestSnap = await transaction.get(requestRef);
    if (!requestSnap.exists) {
      throw new HttpsError('not-found', 'The verification request no longer exists.');
    }
    const data = requestSnap.data();
    if (data.ownerId !== ownerId) {
      throw new HttpsError('failed-precondition', 'The request owner does not match its location.');
    }
    if (data.status !== 'pending') {
      throw new HttpsError('failed-precondition', 'This request has already been reviewed.');
    }
    if (typeof data.submittedByUid !== 'string' || !data.submittedByUid ||
        typeof data.nomineeMemberId !== 'string' || !data.nomineeMemberId) {
      throw new HttpsError('failed-precondition', 'The request is missing nominee identity information.');
    }

    const memberRef = db.collection('users').doc(ownerId)
      .collection('familyMembers').doc(data.nomineeMemberId);
    const memberSnap = await transaction.get(memberRef);
    if (!memberSnap.exists) {
      throw new HttpsError('failed-precondition', 'The linked nominee record no longer exists.');
    }
    const member = memberSnap.data();
    const nomineeEmail = String(member.email || '').trim().toLowerCase();
    const submittedEmail = String(data.submittedByEmail || '').trim().toLowerCase();
    if (member.nominee !== true || !submittedEmail || nomineeEmail !== submittedEmail) {
      throw new HttpsError('failed-precondition', 'The request submitter no longer matches the registered nominee.');
    }

    const reviewed = {
      status: decision,
      reviewedBy: request.auth.uid,
      reviewedAt: FieldValue.serverTimestamp(),
    };
    transaction.update(requestRef, reviewed);

    if (decision === 'approved') {
      const grantRef = db.collection('users').doc(ownerId)
        .collection('vaultAccess').doc(data.submittedByUid);
      transaction.set(grantRef, {
        ownerId,
        nomineeUid: data.submittedByUid,
        requestId,
        active: true,
        grantedBy: request.auth.uid,
        grantedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
    }
  });

  return { success: true, status: decision };
});
