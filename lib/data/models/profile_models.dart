// Profile-specific models


/// Bank details model
class BankDetails {
  final String accountHolderName;
  final String accountNumber;
  final String bankName;
  final String ifscCode;

  BankDetails({
    required this.accountHolderName,
    required this.accountNumber,
    required this.bankName,
    required this.ifscCode,
  });

  factory BankDetails.fromMap(Map<String, dynamic> map) {
    return BankDetails(
      accountHolderName: map['accountHolderName'] ?? '',
      accountNumber: map['accountNumber'] ?? '',
      bankName: map['bankName'] ?? '',
      ifscCode: map['ifscCode'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'accountHolderName': accountHolderName,
      'accountNumber': accountNumber,
      'bankName': bankName,
      'ifscCode': ifscCode,
    };
  }

  bool get isEmpty =>
      accountHolderName.isEmpty &&
      accountNumber.isEmpty &&
      bankName.isEmpty &&
      ifscCode.isEmpty;
}

/// Profile statistics model
class ProfileStats {
  final double averageRating;
  final int totalRatings;
  final double cancellationRate;
  final int totalJobs;
  final int cancelledJobs;

  ProfileStats({
    required this.averageRating,
    required this.totalRatings,
    required this.cancellationRate,
    required this.totalJobs,
    required this.cancelledJobs,
  });

  factory ProfileStats.empty() {
    return ProfileStats(
      averageRating: 0.0,
      totalRatings: 0,
      cancellationRate: 0.0,
      totalJobs: 0,
      cancelledJobs: 0,
    );
  }
}


