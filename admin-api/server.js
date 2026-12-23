
const express = require("express");
const cors = require("cors");

const {
  initializeApp,
  applicationDefault,
  cert,
  getApps,
} = require("firebase-admin/app");

const {
  getAuth,
} = require("firebase-admin/auth");

const {
  getFirestore,
  FieldValue,
} = require("firebase-admin/firestore");

// --------------------------------------------------
// FIREBASE INITIALIZATION
// --------------------------------------------------

if (!getApps().length) {
  if (process.env.FIREBASE_SERVICE_ACCOUNT) {
    const serviceAccount = JSON.parse(
      process.env.FIREBASE_SERVICE_ACCOUNT
    );

    initializeApp({
      credential: cert(serviceAccount),
    });
  } else {
    initializeApp({
      credential: applicationDefault(),
    });
  }
}

const auth = getAuth();
const db = getFirestore();

const app = express();

app.use(cors());
app.use(express.json({ limit: "1mb" }));

// --------------------------------------------------
// CUSTOM ERROR HANDLING
// --------------------------------------------------

class ApiError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

// --------------------------------------------------
// HEALTH CHECK
// --------------------------------------------------

app.get("/", (req, res) => {
  res.status(200).send(
    "Digital Legacy Admin API is running."
  );
});

// --------------------------------------------------
// ADMIN AUTHENTICATION
// --------------------------------------------------

async function verifyAdmin(req) {
  const authorization = req.headers.authorization || "";

  if (!authorization.startsWith("Bearer ")) {
    throw new ApiError(
      401,
      "Missing authentication token."
    );
  }

  const idToken = authorization.substring(7);

  let decodedToken;

  try {
    decodedToken = await auth.verifyIdToken(idToken, true);
  } catch (error) {
    throw new ApiError(
      401,
      "Invalid or expired authentication token."
    );
  }

  if (decodedToken.admin !== true) {
    throw new ApiError(
      403,
      "Administrator access required."
    );
  }

  return decodedToken;
}

// --------------------------------------------------
// NORMAL USER AUTHENTICATION
// --------------------------------------------------


async function verifySignedInUser(req) {
  const authorization = req.headers.authorization || "";

  if (!authorization.startsWith("Bearer ")) {
    throw new ApiError(401, "Missing authentication token.");
  }

  const idToken = authorization.substring(7);

  let decodedToken;

  try {
    decodedToken = await auth.verifyIdToken(idToken, true);
  } catch (error) {
    throw new ApiError(
      401,
      "Invalid or expired authentication token."
    );
  }

  // Never allow administrator account deletion here.
  if (decodedToken.admin === true) {
    throw new ApiError(
      403,
      "Administrator accounts cannot be deleted through this option."
    );
  }

  // Require verified email.
  if (decodedToken.email_verified !== true) {
    throw new ApiError(
      403,
      "Please verify your email before deleting your account."
    );
  }

  // Require recent authentication (within 5 minutes).
  const authenticationTime = decodedToken.auth_time;
  const currentTime = Math.floor(Date.now() / 1000);

  if (
    typeof authenticationTime !== "number" ||
    currentTime - authenticationTime > 300 ||
    authenticationTime > currentTime
  ) {
    throw new ApiError(
      401,
      "Recent authentication required. Please sign in again."
    );
  }

  return decodedToken;
}


// --------------------------------------------------
// REVIEW DEATH VERIFICATION REQUEST
// --------------------------------------------------

app.post("/review-death-request", async (req, res) => {
  try {
    // 1. Verify administrator.
    const admin = await verifyAdmin(req);

    // 2. Read request data.
    const {
      ownerId,
      requestId,
      decision,
    } = req.body || {};

    if (
      typeof ownerId !== "string" ||
      !ownerId.trim() ||
      typeof requestId !== "string" ||
      !requestId.trim()
    ) {
      throw new ApiError(
        400,
        "Invalid ownerId or requestId."
      );
    }

    if (
      decision !== "approved" &&
      decision !== "rejected"
    ) {
      throw new ApiError(
        400,
        "Decision must be approved or rejected."
      );
    }

    // 3. Prepare Firestore document references.
    const requestRef = db
      .collection("users")
      .doc(ownerId)
      .collection("deathRequests")
      .doc(requestId);

    // 4. Perform approval/rejection transaction.
    const result = await db.runTransaction(async (transaction) => {
      const requestSnapshot = await transaction.get(requestRef);

      if (!requestSnapshot.exists) {
        throw new ApiError(
          404,
          "Death verification request not found."
        );
      }

      const requestData = requestSnapshot.data();

      // Verify request belongs to the correct owner.
      if (requestData.ownerId !== ownerId) {
        throw new ApiError(
          403,
          "Request owner does not match."
        );
      }

      // Only pending requests can be reviewed.
      if (requestData.status !== "pending") {
        throw new ApiError(
          409,
          "This request has already been reviewed."
        );
      }

      const nomineeUid = requestData.submittedByUid;
      const nomineeEmail = requestData.submittedByEmail;
      const nomineeMemberId = requestData.nomineeMemberId;

      if (
        typeof nomineeUid !== "string" ||
        !nomineeUid ||
        typeof nomineeEmail !== "string" ||
        !nomineeEmail ||
        typeof nomineeMemberId !== "string" ||
        !nomineeMemberId
      ) {
        throw new ApiError(
          400,
          "The request is missing nominee information."
        );
      }

      // 5. Verify the nominee's registered family record.
      const memberRef = db
        .collection("users")
        .doc(ownerId)
        .collection("familyMembers")
        .doc(nomineeMemberId);

      const memberSnapshot = await transaction.get(memberRef);

      if (!memberSnapshot.exists) {
        throw new ApiError(
          403,
          "Registered nominee record not found."
        );
      }

      const memberData = memberSnapshot.data();

      const registeredEmail = (
        memberData.email || ""
      ).trim().toLowerCase();

      const submittedEmail = nomineeEmail
        .trim()
        .toLowerCase();

      if (
        memberData.nominee !== true ||
        registeredEmail !== submittedEmail
      ) {
        throw new ApiError(
          403,
          "Nominee details do not match the registered family record."
        );
      }

      // 6. Verify nominee Firebase account.
      const nomineeUser = await auth.getUser(nomineeUid);

      const accountEmail = (
        nomineeUser.email || ""
      ).trim().toLowerCase();

      if (
        accountEmail !== submittedEmail ||
        nomineeUser.emailVerified !== true ||
        nomineeUser.disabled === true
      ) {
        throw new ApiError(
          403,
          "Nominee account is not verified or does not match."
        );
      }

      // 7. Update death verification request.
      transaction.update(requestRef, {
        status: decision,
        reviewedBy: admin.uid,
        reviewedAt: FieldValue.serverTimestamp(),
      });

      // 8. Grant access ONLY when approved.
      if (decision === "approved") {
        const grantRef = db
          .collection("users")
          .doc(ownerId)
          .collection("vaultAccess")
          .doc(nomineeUid);

        transaction.set(grantRef, {
          ownerId: ownerId,
          nomineeUid: nomineeUid,
          nomineeEmail: submittedEmail,
          requestId: requestId,
          active: true,
          grantedBy: admin.uid,
          grantedAt: FieldValue.serverTimestamp(),
        });
      }

      return {
        status: decision,
        nomineeUid: nomineeUid,
        ownerId: ownerId,
      };
    });

    // 9. Return success.
    return res.status(200).json({
      success: true,
      message:
        decision === "approved"
          ? "Death verification approved. Vault access granted."
          : "Death verification rejected. No vault access granted.",
      data: result,
    });

  } catch (error) {
    console.error(
      "Review request error:",
      error
    );

    const status =
      error instanceof ApiError
        ? error.status
        : 500;

    return res.status(status).json({
      success: false,
      message:
        error instanceof ApiError
          ? error.message
          : "An internal server error occurred.",
    });
  }
});

// --------------------------------------------------
// DELETE OWN ACCOUNT AND ASSOCIATED DATA
// --------------------------------------------------


app.delete("/delete-account", async (req, res) => {
  try {
    // 1. Authenticate the current user.
    const user = await verifySignedInUser(req);
    const uid = user.uid;

    console.log("Account deletion requested:", uid);

    // 2. Find nominee access grants belonging to this user.
    const grantSnapshot = await db
      .collectionGroup("vaultAccess")
      .where("nomineeUid", "==", uid)
      .get();

    // 3. Find death verification requests submitted by this user.
    const requestSnapshot = await db
      .collectionGroup("deathRequests")
      .where("submittedByUid", "==", uid)
      .get();

    // 4. Remove this nominee's access grants from other vaults.
    for (const document of grantSnapshot.docs) {
      await db.recursiveDelete(document.ref);
    }

    // 5. Remove death requests submitted by this account.
    for (const document of requestSnapshot.docs) {
      await db.recursiveDelete(document.ref);
    }

    // 6. Delete the current user's entire Firestore data tree.
    const userRef = db
      .collection("users")
      .doc(uid);

    await db.recursiveDelete(userRef);

    // 7. Delete Firebase Authentication account LAST.
    await auth.deleteUser(uid);

    console.log("Account deletion completed:", uid);

    return res.status(200).json({
      success: true,
      message: "Account and associated data deleted successfully.",
    });

  } catch (error) {
    console.error("Account deletion error:", error);

    const status =
      error instanceof ApiError
        ? error.status
        : 500;

    return res.status(status).json({
      success: false,
      message:
        error instanceof ApiError
          ? error.message
          : "Account deletion could not be completed. Please contact support.",
    });
  }
});


// --------------------------------------------------
// SERVER START
// --------------------------------------------------

const PORT = process.env.PORT || 3000;

app.listen(PORT, "0.0.0.0", () => {
  console.log(
    `Digital Legacy Admin API running on port ${PORT}`
  );
});
