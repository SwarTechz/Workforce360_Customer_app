/**
 * Sample Block History Test Data
 *
 * This file contains sample data for testing the block history feature.
 * Use Firebase Console or a script to add this data to Firestore.
 */

// Sample 1: Company with Active Block (Fraud Industry)
const activeBlockSample = {
  collectionPath: 'block_history',
  documentId: 'block_001',
  data: {
    id: 'block_001',
    companyId: 'C001', // Replace with your test company ID
    reason: 'fraudIndustry',
    customReason: null,
    description: 'Multiple reports of fake job postings and fraudulent payment practices. Investigation revealed systematic fraud patterns.',
    blockedAt: new Date('2024-11-15T10:30:00'),
    blockedBy: 'Admin John Doe',
    blockedByEmail: 'admin@workforce360.com',
    unblockedAt: null,
    unblockedBy: null,
    unblockedByEmail: null,
    unblockReason: null,
    isActive: true,
    metadata: {
      investigationId: 'INV-2024-001',
      reportCount: 5,
      severity: 'high'
    }
  }
};

// Update company status to blocked
const companyUpdateForActiveBlock = {
  collectionPath: 'companies_users',
  documentId: 'C001', // Replace with your test company ID
  data: {
    status: 'blocked'
  }
};

// Sample 2: Resolved Block (Incomplete Payment)
const resolvedBlockSample1 = {
  collectionPath: 'block_history',
  documentId: 'block_002',
  data: {
    id: 'block_002',
    companyId: 'C001',
    reason: 'incompletePayment',
    customReason: null,
    description: 'Outstanding payment of ₹45,000 for Q3 2024 platform fees. Multiple reminders sent without response.',
    blockedAt: new Date('2024-09-01T14:00:00'),
    blockedBy: 'Admin Sarah Smith',
    blockedByEmail: 'sarah@workforce360.com',
    unblockedAt: new Date('2024-09-15T16:30:00'),
    unblockedBy: 'Admin Sarah Smith',
    unblockedByEmail: 'sarah@workforce360.com',
    unblockReason: 'Full payment received and verified. Account restored to good standing.',
    isActive: false,
    metadata: {
      invoiceId: 'INV-Q3-2024',
      amountDue: 45000,
      paymentReceived: true,
      paymentDate: '2024-09-15'
    }
  }
};

// Sample 3: Resolved Block (Worker Complaints)
const resolvedBlockSample2 = {
  collectionPath: 'block_history',
  documentId: 'block_003',
  data: {
    id: 'block_003',
    companyId: 'C001',
    reason: 'workerComplaints',
    customReason: null,
    description: 'Seven workers filed complaints regarding unsafe working conditions and lack of proper safety equipment. OSHA standards violation reported.',
    blockedAt: new Date('2024-07-10T09:00:00'),
    blockedBy: 'Admin Mike Johnson',
    blockedByEmail: 'mike@workforce360.com',
    unblockedAt: new Date('2024-08-01T11:00:00'),
    unblockedBy: 'Admin Mike Johnson',
    unblockedByEmail: 'mike@workforce360.com',
    unblockReason: 'Company completed safety audit, updated facilities, and provided proper equipment. All workers confirmed improvements. Safety certification obtained.',
    isActive: false,
    metadata: {
      complaintCount: 7,
      auditDate: '2024-07-25',
      auditResult: 'passed',
      certificationId: 'SAFETY-2024-C001'
    }
  }
};

// Sample 4: Resolved Block (Document Fraud)
const resolvedBlockSample3 = {
  collectionPath: 'block_history',
  documentId: 'block_004',
  data: {
    id: 'block_004',
    companyId: 'C001',
    reason: 'documentFraud',
    customReason: null,
    description: 'Submitted registration certificate was identified as forged. Cross-verification with government database failed.',
    blockedAt: new Date('2024-05-20T13:30:00'),
    blockedBy: 'Admin Admin Panel',
    blockedByEmail: 'compliance@workforce360.com',
    unblockedAt: new Date('2024-06-10T10:00:00'),
    unblockedBy: 'Admin Admin Panel',
    unblockedByEmail: 'compliance@workforce360.com',
    unblockReason: 'Company provided authentic documents verified by government portal. Previous submission was an administrative error with scanned copy.',
    isActive: false,
    metadata: {
      documentType: 'registration_certificate',
      verificationStatus: 'verified',
      governmentVerificationId: 'GOV-VERIFY-2024-1234'
    }
  }
};

// Sample 5: Disciplinary Action (Resolved)
const resolvedBlockSample4 = {
  collectionPath: 'block_history',
  documentId: 'block_005',
  data: {
    id: 'block_005',
    companyId: 'C001',
    reason: 'disciplinaryAction',
    customReason: null,
    description: 'Violation of platform terms: Attempted to hire workers off-platform to avoid fees. Multiple instances detected.',
    blockedAt: new Date('2024-03-15T08:00:00'),
    blockedBy: 'Admin Lisa Wong',
    blockedByEmail: 'lisa@workforce360.com',
    unblockedAt: new Date('2024-04-01T09:00:00'),
    unblockedBy: 'Admin Lisa Wong',
    unblockedByEmail: 'lisa@workforce360.com',
    unblockReason: 'Company acknowledged violation, paid penalty fee, and agreed to terms compliance training. No further violations detected during probation period.',
    isActive: false,
    metadata: {
      violationType: 'off_platform_hiring',
      instanceCount: 3,
      penaltyAmount: 10000,
      penaltyPaid: true,
      trainingCompleted: true
    }
  }
};

// Sample 6: Different Company - No Blocks (Good Standing)
const goodStandingCompany = {
  collectionPath: 'companies_users',
  documentId: 'C002',
  data: {
    status: 'active',
    // ... other company fields
  }
};

// Sample 7: Company Under Review
const underReviewBlock = {
  collectionPath: 'block_history',
  documentId: 'block_006',
  data: {
    id: 'block_006',
    companyId: 'C003',
    reason: 'suspiciousActivity',
    customReason: null,
    description: 'Unusual pattern of job postings and cancellations detected. Account under review for potential system abuse.',
    blockedAt: new Date('2024-11-20T15:00:00'),
    blockedBy: 'Automated System',
    blockedByEmail: 'system@workforce360.com',
    unblockedAt: null,
    unblockedBy: null,
    unblockedByEmail: null,
    unblockReason: null,
    isActive: true,
    metadata: {
      detectionMethod: 'automated',
      anomalyScore: 0.85,
      reviewDeadline: '2024-11-27'
    }
  }
};

const underReviewCompany = {
  collectionPath: 'companies_users',
  documentId: 'C003',
  data: {
    status: 'underReview'
  }
};

// Sample 8: Custom Reason Block
const customReasonBlock = {
  collectionPath: 'block_history',
  documentId: 'block_007',
  data: {
    id: 'block_007',
    companyId: 'C004',
    reason: 'other',
    customReason: 'Company merger pending regulatory approval',
    description: 'Account temporarily suspended while merger with ABC Industries is under regulatory review. All pending obligations must be settled before merger completion.',
    blockedAt: new Date('2024-11-01T12:00:00'),
    blockedBy: 'Admin Corporate Affairs',
    blockedByEmail: 'corporate@workforce360.com',
    unblockedAt: null,
    unblockedBy: null,
    unblockedByEmail: null,
    unblockReason: null,
    isActive: true,
    metadata: {
      mergerPartner: 'ABC Industries',
      regulatoryBody: 'Competition Commission',
      expectedResolutionDate: '2024-12-15'
    }
  }
};

// Instructions for adding data:
/*
  1. Go to Firebase Console > Firestore Database
  2. For each sample above:
     - Navigate to the collection specified in 'collectionPath'
     - Create/Update document with ID from 'documentId'
     - Set the fields from 'data' object

  3. Or use Firebase Admin SDK:

  const admin = require('firebase-admin');
  const db = admin.firestore();

  async function addSampleData() {
    const samples = [
      activeBlockSample,
      companyUpdateForActiveBlock,
      resolvedBlockSample1,
      resolvedBlockSample2,
      resolvedBlockSample3,
      resolvedBlockSample4,
      // ... add more as needed
    ];

    for (const sample of samples) {
      await db.collection(sample.collectionPath)
        .doc(sample.documentId)
        .set(sample.data, { merge: true });
      console.log(`Added ${sample.documentId} to ${sample.collectionPath}`);
    }
  }

  addSampleData().then(() => console.log('Done!'));
*/

// Export for use in scripts
if (typeof module !== 'undefined' && module.exports) {
  module.exports = {
    activeBlockSample,
    companyUpdateForActiveBlock,
    resolvedBlockSample1,
    resolvedBlockSample2,
    resolvedBlockSample3,
    resolvedBlockSample4,
    goodStandingCompany,
    underReviewBlock,
    underReviewCompany,
    customReasonBlock
  };
}

