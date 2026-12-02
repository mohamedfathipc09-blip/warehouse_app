/// Shared constants for the warehouse app.
const kFakeEmailDomain = 'company.local';

const kAppName = 'مستودع الشركة';

/// Trades (المهن). The key is stored in Firestore, the label is shown in the UI.
const Map<String, String> kTrades = {
  'electrical': 'كهرباء',
  'plumbing': 'سباكة',
  'carpentry': 'نجارة',
  'painting': 'دهانات',
  'hvac': 'تكييف',
  'welding': 'حدادة ولحام',
  'tiling': 'بلاط وسيراميك',
  'general': 'عام',
};

class Collections {
  static const users = 'users';
  static const usernames = 'usernames';
  static const items = 'items';
  static const movements = 'movements';
  static const projects = 'projects';
  static const receipts = 'receipts';
  static const custody = 'custody';
  static const purchaseRequests = 'purchases';
  static const auditLogs = 'auditLogs';
  static const pendingWithdrawals = 'pendingWithdrawals';
  static const requests = 'purchaseRequests';
  static const counters = 'counters';
  static const notifications = 'notifications';
  static const requestsCounterDoc = 'purchaseRequests';
  static const config = 'config';
  static const appConfigDoc = 'app';
}

class Roles {
  static const admin = 'admin';
  static const technician = 'technician';
  static const storekeeper = 'storekeeper';
}
