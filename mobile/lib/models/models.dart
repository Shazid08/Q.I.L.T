double _d(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

double? _dOpt(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

int _i(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

int? _iOpt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

bool _b(dynamic v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v.toLowerCase() == 'true';
  return fallback;
}

String? _sOpt(dynamic v) => v is String && v.isNotEmpty ? v : null;

class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.activeCompanyId,
    required this.companyRole,
    required this.canManagePlatform,
    required this.emailVerified,
  });

  final int id;
  final String email;
  final String fullName;
  final String role;
  final int? activeCompanyId;
  final String? companyRole;
  final bool canManagePlatform;
  final bool emailVerified;

  bool get isAdmin => (companyRole ?? role) == 'admin' || canManagePlatform;
  bool get isManager => (companyRole ?? role) == 'manager';

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    id: _i(j['id']),
    email: (j['email'] as String?) ?? '',
    fullName: (j['full_name'] as String?) ?? '',
    role: (j['role'] as String?) ?? 'staff',
    activeCompanyId: _iOpt(j['active_company_id']),
    companyRole: _sOpt(j['company_role']),
    canManagePlatform: _b(j['can_manage_platform']),
    emailVerified: _b(j['email_verified'], true),
  );
}

class AuthConfig {
  const AuthConfig({
    required this.passwordSignupEnabled,
    required this.passwordResetEnabled,
    required this.hasBackendGoogle,
  });

  final bool passwordSignupEnabled;
  final bool passwordResetEnabled;
  final bool hasBackendGoogle;

  factory AuthConfig.fromJson(Map<String, dynamic> j) {
    final providers = (j['providers'] as List? ?? const []);
    final hasGoogle = providers.any((p) => p is Map && p['id'] == 'google');
    return AuthConfig(
      passwordSignupEnabled: _b(j['password_signup_enabled']),
      passwordResetEnabled: _b(j['password_reset_enabled']),
      hasBackendGoogle: hasGoogle,
    );
  }
}

class CompanyListItem {
  const CompanyListItem({
    required this.id,
    required this.name,
    this.nickname,
    required this.gst,
    this.currencyCode,
    required this.isActive,
  });

  final int id;
  final String name;
  final String? nickname;
  final String gst;
  final String? currencyCode;
  final bool isActive;

  String get displayName =>
      (nickname != null && nickname!.trim().isNotEmpty)
          ? nickname!.trim()
          : name;

  factory CompanyListItem.fromJson(Map<String, dynamic> j) => CompanyListItem(
    id: _i(j['id']),
    name: (j['name'] as String?) ?? 'Business',
    nickname: _sOpt(j['nickname']),
    gst: (j['gst'] as String?) ?? '',
    currencyCode: _sOpt(j['currency_code']),
    isActive: _b(j['is_active'], true),
  );
}

class CompanyProfile {
  const CompanyProfile({
    required this.id,
    required this.name,
    this.nickname,
    required this.address,
    required this.gst,
    this.pan,
    this.tan,
    required this.phoneNumber,
    required this.currencyCode,
    this.email,
    this.website,
    this.bankName,
    this.branchName,
    this.accountName,
    this.accountNumber,
    this.ifscCode,
    required this.isCompositionDealer,
    required this.enableTcs,
    required this.enablePurchaseTds,
    required this.enableSalesPersons,
    required this.defaultPdfPaper,
    required this.invoiceDesign,
    required this.showSkuOnPdf,
    required this.showPayQrOnInvoice,
  });

  final int id;
  final String name;
  final String? nickname;
  final String address;
  final String gst;
  final String? pan;
  final String? tan;
  final String phoneNumber;
  final String currencyCode;
  final String? email;
  final String? website;
  final String? bankName;
  final String? branchName;
  final String? accountName;
  final String? accountNumber;
  final String? ifscCode;
  final bool isCompositionDealer;
  final bool enableTcs;
  final bool enablePurchaseTds;
  final bool enableSalesPersons;
  final String defaultPdfPaper;
  final String invoiceDesign;
  final bool showSkuOnPdf;
  final bool showPayQrOnInvoice;

  String get displayName =>
      (nickname != null && nickname!.trim().isNotEmpty)
          ? nickname!.trim()
          : name;

  bool get isConfigured =>
      name.trim().isNotEmpty && name.trim() != 'My Business';

  factory CompanyProfile.fromJson(Map<String, dynamic> j) => CompanyProfile(
    id: _i(j['id']),
    name: (j['name'] as String?) ?? '',
    nickname: _sOpt(j['nickname']),
    address: (j['address'] as String?) ?? '',
    gst: (j['gst'] as String?) ?? '',
    pan: _sOpt(j['pan']),
    tan: _sOpt(j['tan']),
    phoneNumber: (j['phone_number'] as String?) ?? '',
    currencyCode: (j['currency_code'] as String?) ?? 'INR',
    email: _sOpt(j['email']),
    website: _sOpt(j['website']),
    bankName: _sOpt(j['bank_name']),
    branchName: _sOpt(j['branch_name']),
    accountName: _sOpt(j['account_name']),
    accountNumber: _sOpt(j['account_number']),
    ifscCode: _sOpt(j['ifsc_code']),
    isCompositionDealer: _b(j['is_composition_dealer']),
    enableTcs: _b(j['enable_tcs']),
    enablePurchaseTds: _b(j['enable_purchase_tds']),
    enableSalesPersons: _b(j['enable_sales_persons']),
    defaultPdfPaper: (j['default_pdf_paper'] as String?) ?? 'a4',
    invoiceDesign: (j['invoice_design'] as String?) ?? 'standard',
    showSkuOnPdf: _b(j['show_sku_on_pdf']),
    showPayQrOnInvoice: _b(j['show_pay_qr_on_invoice']),
  );
}

class FinancialYear {
  const FinancialYear({
    required this.id,
    required this.label,
    required this.startDate,
    required this.endDate,
    required this.isActive,
  });

  final int id;
  final String label;
  final String startDate;
  final String endDate;
  final bool isActive;

  factory FinancialYear.fromJson(Map<String, dynamic> j) => FinancialYear(
    id: _i(j['id']),
    label: (j['label'] as String?) ?? '',
    startDate: (j['start_date'] as String?) ?? '',
    endDate: (j['end_date'] as String?) ?? '',
    isActive: _b(j['is_active']),
  );
}

class DashboardMetrics {
  const DashboardMetrics({
    required this.currencyCode,
    required this.totalSales,
    required this.thisMonthSales,
    required this.totalPurchases,
    required this.salesInvoiceCount,
    required this.purchaseInvoiceCount,
    required this.outstandingAmount,
    required this.overdueAmount,
    required this.overdueCount,
    required this.unpaidCount,
    required this.receivedTotal,
    required this.thisMonthReceived,
    required this.totalProducts,
    required this.lowStockCount,
    required this.outOfStockCount,
    required this.stockValue,
    required this.monthly,
    required this.topProducts,
  });

  final String currencyCode;
  final double totalSales;
  final double thisMonthSales;
  final double totalPurchases;
  final int salesInvoiceCount;
  final int purchaseInvoiceCount;
  final double outstandingAmount;
  final double overdueAmount;
  final int overdueCount;
  final int unpaidCount;
  final double receivedTotal;
  final double thisMonthReceived;
  final int totalProducts;
  final int lowStockCount;
  final int outOfStockCount;
  final double stockValue;
  final List<({String label, double sales, double purchases, double receipts})>
  monthly;
  final List<({int productId, String name, double quantity, double revenue})>
  topProducts;

  factory DashboardMetrics.fromJson(Map<String, dynamic> j) {
    final sales = (j['sales'] as Map?) ?? const {};
    final receivables = (j['receivables'] as Map?) ?? const {};
    final payments = (j['payments'] as Map?) ?? const {};
    final catalog = (j['catalog'] as Map?) ?? const {};
    final inv = (j['inventory'] as Map?) ?? const {};
    final charts = (j['charts'] as Map?) ?? const {};

    return DashboardMetrics(
      currencyCode: (j['currency_code'] as String?) ?? 'INR',
      totalSales: _d(sales['total_sales']),
      thisMonthSales: _d(sales['this_month_sales']),
      totalPurchases: _d(sales['total_purchases']),
      salesInvoiceCount: _i(sales['sales_invoice_count']),
      purchaseInvoiceCount: _i(sales['purchase_invoice_count']),
      outstandingAmount: _d(receivables['outstanding_amount']),
      overdueAmount: _d(receivables['overdue_amount']),
      overdueCount: _i(receivables['overdue_count']),
      unpaidCount: _i(receivables['unpaid_count']),
      receivedTotal: _d(payments['received_total']),
      thisMonthReceived: _d(payments['this_month_received']),
      totalProducts: _i(catalog['total_products']),
      lowStockCount: _i(inv['low_stock_count']),
      outOfStockCount: _i(inv['out_of_stock_count']),
      stockValue: _d(inv['stock_value']),
      monthly: (charts['monthly'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (m) => (
              label: (m['label'] as String?) ?? '',
              sales: _d(m['sales']),
              purchases: _d(m['purchases']),
              receipts: _d(m['receipts']),
            ),
          )
          .toList(),
      topProducts: (charts['top_products'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (p) => (
              productId: _i(p['product_id']),
              name: (p['name'] as String?) ?? '',
              quantity: _d(p['quantity']),
              revenue: _d(p['revenue']),
            ),
          )
          .toList(),
    );
  }
}

class Product {
  const Product({
    required this.id,
    required this.sku,
    required this.name,
    this.description,
    this.hsnSac,
    required this.price,
    this.purchasePrice,
    this.reorderLevel,
    required this.gstRate,
    required this.unit,
    required this.allowDecimal,
    required this.maintainInventory,
    required this.trackSerials,
    required this.isProducable,
  });

  final int id;
  final String sku;
  final String name;
  final String? description;
  final String? hsnSac;
  final double price;
  final double? purchasePrice;
  final double? reorderLevel;
  final double gstRate;
  final String unit;
  final bool allowDecimal;
  final bool maintainInventory;
  final bool trackSerials;
  final bool isProducable;

  factory Product.fromJson(Map<String, dynamic> j) => Product(
    id: _i(j['id']),
    sku: (j['sku'] as String?) ?? '',
    name: (j['name'] as String?) ?? '',
    description: _sOpt(j['description']),
    hsnSac: _sOpt(j['hsn_sac']),
    price: _d(j['price']),
    purchasePrice: _dOpt(j['purchase_price']),
    reorderLevel: _dOpt(j['reorder_level']),
    gstRate: _d(j['gst_rate'], 18),
    unit: (j['unit'] as String?) ?? 'pcs',
    allowDecimal: _b(j['allow_decimal']),
    maintainInventory: _b(j['maintain_inventory'], true),
    trackSerials: _b(j['track_serials']),
    isProducable: _b(j['is_producable']),
  );
}

class InventoryRow {
  const InventoryRow({
    required this.productId,
    required this.productName,
    required this.sku,
    required this.unit,
    required this.price,
    required this.quantity,
    this.reorderLevel,
    required this.maintainInventory,
  });

  final int productId;
  final String productName;
  final String sku;
  final String unit;
  final double price;
  final double quantity;
  final double? reorderLevel;
  final bool maintainInventory;

  factory InventoryRow.fromJson(Map<String, dynamic> j) => InventoryRow(
    productId: _i(j['product_id']),
    productName: (j['product_name'] as String?) ?? '',
    sku: (j['sku'] as String?) ?? '',
    unit: (j['unit'] as String?) ?? 'pcs',
    price: _d(j['price']),
    quantity: _d(j['quantity']),
    reorderLevel: _dOpt(j['reorder_level']),
    maintainInventory: _b(j['maintain_inventory'], true),
  );
}

class Ledger {
  const Ledger({
    required this.id,
    required this.name,
    required this.address,
    required this.gst,
    this.pan,
    this.partyType,
    this.openingBalance,
    this.balance,
    required this.phoneNumber,
    this.email,
  });

  final int id;
  final String name;
  final String address;
  final String gst;
  final String? pan;
  final String? partyType;
  final double? openingBalance;
  final double? balance;
  final String phoneNumber;
  final String? email;

  factory Ledger.fromJson(Map<String, dynamic> j) => Ledger(
    id: _i(j['id']),
    name: (j['name'] as String?) ?? '',
    address: (j['address'] as String?) ?? '',
    gst: (j['gst'] as String?) ?? '',
    pan: _sOpt(j['pan']),
    partyType: _sOpt(j['party_type']),
    openingBalance: _dOpt(j['opening_balance']),
    balance: _dOpt(j['balance']),
    phoneNumber: (j['phone_number'] as String?) ?? '',
    email: _sOpt(j['email']),
  );
}

class InvoiceItem {
  const InvoiceItem({
    required this.id,
    required this.productId,
    this.productName,
    this.hsnSac,
    required this.quantity,
    required this.unitPrice,
    required this.gstRate,
    required this.taxableAmount,
    required this.taxAmount,
    required this.lineTotal,
    this.description,
  });

  final int id;
  final int productId;
  final String? productName;
  final String? hsnSac;
  final double quantity;
  final double unitPrice;
  final double gstRate;
  final double taxableAmount;
  final double taxAmount;
  final double lineTotal;
  final String? description;

  factory InvoiceItem.fromJson(Map<String, dynamic> j) => InvoiceItem(
    id: _i(j['id']),
    productId: _i(j['product_id']),
    productName: _sOpt(j['product_name']),
    hsnSac: _sOpt(j['hsn_sac']),
    quantity: _d(j['quantity'], 1),
    unitPrice: _d(j['unit_price']),
    gstRate: _d(j['gst_rate'], 18),
    taxableAmount: _d(j['taxable_amount']),
    taxAmount: _d(j['tax_amount']),
    lineTotal: _d(j['line_total']),
    description: _sOpt(j['description']),
  );
}

class Invoice {
  const Invoice({
    required this.id,
    this.invoiceNumber,
    this.ledgerId,
    this.ledgerName,
    this.ledgerGst,
    this.ledgerPhone,
    this.companyCurrencyCode,
    required this.voucherType,
    required this.isBillOfSupply,
    required this.status,
    required this.taxInclusive,
    required this.applyRoundOff,
    required this.roundOffAmount,
    required this.taxableAmount,
    required this.totalTaxAmount,
    required this.cgstAmount,
    required this.sgstAmount,
    required this.igstAmount,
    required this.totalAmount,
    required this.invoiceDate,
    this.dueDate,
    required this.paidAmount,
    required this.remainingAmount,
    required this.outstandingAmount,
    required this.paymentStatus,
    this.supplierInvoiceNumber,
    this.referenceNotes,
    required this.items,
  });

  final int id;
  final String? invoiceNumber;
  final int? ledgerId;
  final String? ledgerName;
  final String? ledgerGst;
  final String? ledgerPhone;
  final String? companyCurrencyCode;
  final String voucherType;
  final bool isBillOfSupply;
  final String status;
  final bool taxInclusive;
  final bool applyRoundOff;
  final double roundOffAmount;
  final double taxableAmount;
  final double totalTaxAmount;
  final double cgstAmount;
  final double sgstAmount;
  final double igstAmount;
  final double totalAmount;
  final String invoiceDate;
  final String? dueDate;
  final double paidAmount;
  final double remainingAmount;
  final double outstandingAmount;
  final String paymentStatus;
  final String? supplierInvoiceNumber;
  final String? referenceNotes;
  final List<InvoiceItem> items;

  factory Invoice.fromJson(Map<String, dynamic> j) => Invoice(
    id: _i(j['id']),
    invoiceNumber: _sOpt(j['invoice_number']),
    ledgerId: _iOpt(j['ledger_id']),
    ledgerName: _sOpt(j['ledger_name']),
    ledgerGst: _sOpt(j['ledger_gst']),
    ledgerPhone: _sOpt(j['ledger_phone']),
    companyCurrencyCode: _sOpt(j['company_currency_code']),
    voucherType: (j['voucher_type'] as String?) ?? 'sales',
    isBillOfSupply: _b(j['is_bill_of_supply']),
    status: (j['status'] as String?) ?? 'active',
    taxInclusive: _b(j['tax_inclusive']),
    applyRoundOff: _b(j['apply_round_off'], true),
    roundOffAmount: _d(j['round_off_amount']),
    taxableAmount: _d(j['taxable_amount']),
    totalTaxAmount: _d(j['total_tax_amount']),
    cgstAmount: _d(j['cgst_amount']),
    sgstAmount: _d(j['sgst_amount']),
    igstAmount: _d(j['igst_amount']),
    totalAmount: _d(j['total_amount']),
    invoiceDate: (j['invoice_date'] as String?) ?? '',
    dueDate: _sOpt(j['due_date']),
    paidAmount: _d(j['paid_amount']),
    remainingAmount: _d(j['remaining_amount']),
    outstandingAmount: _d(j['outstanding_amount']),
    paymentStatus: (j['payment_status'] as String?) ?? 'unpaid',
    supplierInvoiceNumber: _sOpt(j['supplier_invoice_number']),
    referenceNotes: _sOpt(j['reference_notes']),
    items: (j['items'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(InvoiceItem.fromJson)
        .toList(),
  );
}

class QuotationItem {
  const QuotationItem({
    required this.id,
    required this.productId,
    this.productName,
    this.hsnSac,
    required this.quantity,
    required this.unitPrice,
    required this.gstRate,
    required this.taxableAmount,
    required this.taxAmount,
    required this.lineTotal,
    this.description,
  });

  final int id;
  final int productId;
  final String? productName;
  final String? hsnSac;
  final double quantity;
  final double unitPrice;
  final double gstRate;
  final double taxableAmount;
  final double taxAmount;
  final double lineTotal;
  final String? description;

  factory QuotationItem.fromJson(Map<String, dynamic> j) => QuotationItem(
    id: _i(j['id']),
    productId: _i(j['product_id']),
    productName: _sOpt(j['product_name']),
    hsnSac: _sOpt(j['hsn_sac']),
    quantity: _d(j['quantity'], 1),
    unitPrice: _d(j['unit_price']),
    gstRate: _d(j['gst_rate'], 18),
    taxableAmount: _d(j['taxable_amount']),
    taxAmount: _d(j['tax_amount']),
    lineTotal: _d(j['line_total']),
    description: _sOpt(j['description']),
  );
}

class Quotation {
  const Quotation({
    required this.id,
    required this.documentType,
    required this.quotationNumber,
    required this.displayStatus,
    required this.quotationDate,
    this.validUntil,
    required this.ledgerId,
    this.ledgerName,
    this.ledgerGst,
    this.taxableAmount = 0,
    required this.totalAmount,
    required this.totalTaxAmount,
    this.cgstAmount = 0,
    this.sgstAmount = 0,
    this.igstAmount = 0,
    this.roundOffAmount = 0,
    this.taxInclusive = false,
    this.applyRoundOff = false,
    this.referenceNotes,
    this.convertedInvoiceId,
    this.items = const [],
  });

  final int id;
  final String documentType;
  final String quotationNumber;
  final String displayStatus;
  final String quotationDate;
  final String? validUntil;
  final int ledgerId;
  final String? ledgerName;
  final String? ledgerGst;
  final double taxableAmount;
  final double totalAmount;
  final double totalTaxAmount;
  final double cgstAmount;
  final double sgstAmount;
  final double igstAmount;
  final double roundOffAmount;
  final bool taxInclusive;
  final bool applyRoundOff;
  final String? referenceNotes;
  final int? convertedInvoiceId;
  final List<QuotationItem> items;

  bool get isProforma => documentType == 'proforma';

  factory Quotation.fromJson(Map<String, dynamic> j) => Quotation(
    id: _i(j['id']),
    documentType: (j['document_type'] as String?) ?? 'quotation',
    quotationNumber: (j['quotation_number'] as String?) ?? '',
    displayStatus:
        (j['display_status'] as String?) ?? (j['status'] as String?) ?? 'open',
    quotationDate: (j['quotation_date'] as String?) ?? '',
    validUntil: _sOpt(j['valid_until']),
    ledgerId: _i(j['ledger_id']),
    ledgerName: _sOpt(j['ledger_name']),
    ledgerGst: _sOpt(j['ledger_gst']),
    taxableAmount: _d(j['taxable_amount']),
    totalAmount: _d(j['total_amount']),
    totalTaxAmount: _d(j['total_tax_amount']),
    cgstAmount: _d(j['cgst_amount']),
    sgstAmount: _d(j['sgst_amount']),
    igstAmount: _d(j['igst_amount']),
    roundOffAmount: _d(j['round_off_amount']),
    taxInclusive: _b(j['tax_inclusive']),
    applyRoundOff: _b(j['apply_round_off']),
    referenceNotes: _sOpt(j['reference_notes']),
    convertedInvoiceId: _iOpt(j['converted_invoice_id']),
    items: (j['items'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(QuotationItem.fromJson)
        .toList(),
  );
}

class DeliveryChallan {
  const DeliveryChallan({
    required this.id,
    required this.challanNumber,
    required this.status,
    required this.purposeLabel,
    required this.challanDate,
    this.ledgerName,
    required this.totalAmount,
    this.invoiceId,
  });

  final int id;
  final String challanNumber;
  final String status;
  final String purposeLabel;
  final String challanDate;
  final String? ledgerName;
  final double totalAmount;
  final int? invoiceId;

  factory DeliveryChallan.fromJson(Map<String, dynamic> j) => DeliveryChallan(
    id: _i(j['id']),
    challanNumber: (j['challan_number'] as String?) ?? '',
    status: (j['status'] as String?) ?? 'open',
    purposeLabel: (j['purpose_label'] as String?) ?? 'Delivery',
    challanDate: (j['challan_date'] as String?) ?? '',
    ledgerName: _sOpt(j['ledger_name']),
    totalAmount: _d(j['total_amount']),
    invoiceId: _iOpt(j['invoice_id']),
  );
}

class CreditNote {
  const CreditNote({
    required this.id,
    required this.creditNoteNumber,
    required this.creditNoteType,
    required this.direction,
    required this.status,
    this.creditNoteDate,
    required this.totalAmount,
    this.reason,
  });

  final int id;
  final String creditNoteNumber;
  final String creditNoteType;
  final String direction;
  final String status;
  final String? creditNoteDate;
  final double totalAmount;
  final String? reason;

  factory CreditNote.fromJson(Map<String, dynamic> j) => CreditNote(
    id: _i(j['id']),
    creditNoteNumber: (j['credit_note_number'] as String?) ?? '',
    creditNoteType: (j['credit_note_type'] as String?) ?? 'return',
    direction: (j['direction'] as String?) ?? 'outward',
    status: (j['status'] as String?) ?? 'active',
    creditNoteDate: _sOpt(j['credit_note_date']),
    totalAmount: _d(j['total_amount']),
    reason: _sOpt(j['reason']),
  );
}

class Payment {
  const Payment({
    required this.id,
    this.ledgerId,
    required this.voucherType,
    required this.amount,
    this.accountDisplayName,
    required this.date,
    this.paymentNumber,
    this.mode,
    this.reference,
    this.notes,
    required this.status,
  });

  final int id;
  final int? ledgerId;
  final String voucherType;
  final double amount;
  final String? accountDisplayName;
  final String date;
  final String? paymentNumber;
  final String? mode;
  final String? reference;
  final String? notes;
  final String status;

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
    id: _i(j['id']),
    ledgerId: _iOpt(j['ledger_id']),
    voucherType: (j['voucher_type'] as String?) ?? 'receipt',
    amount: _d(j['amount']),
    accountDisplayName: _sOpt(j['account_display_name']),
    date: (j['date'] as String?) ?? '',
    paymentNumber: _sOpt(j['payment_number']),
    mode: _sOpt(j['mode']),
    reference: _sOpt(j['reference']),
    notes: _sOpt(j['notes']),
    status: (j['status'] as String?) ?? 'active',
  );
}

class CompanyAccount {
  const CompanyAccount({
    required this.id,
    required this.accountType,
    required this.displayName,
    this.upiVpa,
    required this.openingBalance,
    required this.isActive,
  });

  final int id;
  final String accountType;
  final String displayName;
  final String? upiVpa;
  final double openingBalance;
  final bool isActive;

  factory CompanyAccount.fromJson(Map<String, dynamic> j) => CompanyAccount(
    id: _i(j['id']),
    accountType: (j['account_type'] as String?) ?? 'bank',
    displayName: (j['display_name'] as String?) ?? '',
    upiVpa: _sOpt(j['upi_vpa']),
    openingBalance: _d(j['opening_balance']),
    isActive: _b(j['is_active'], true),
  );
}

class SalesPerson {
  const SalesPerson({
    required this.id,
    required this.name,
    required this.isActive,
  });

  final int id;
  final String name;
  final bool isActive;

  factory SalesPerson.fromJson(Map<String, dynamic> j) => SalesPerson(
    id: _i(j['id']),
    name: (j['name'] as String?) ?? '',
    isActive: _b(j['is_active'], true),
  );
}

class InvoiceSeries {
  const InvoiceSeries({
    required this.id,
    required this.voucherType,
    required this.prefix,
    required this.suffix,
    required this.nextSequence,
    required this.separator,
  });

  final int id;
  final String voucherType;
  final String prefix;
  final String suffix;
  final int nextSequence;
  final String separator;

  factory InvoiceSeries.fromJson(Map<String, dynamic> j) => InvoiceSeries(
    id: _i(j['id']),
    voucherType: (j['voucher_type'] as String?) ?? 'sales',
    prefix: (j['prefix'] as String?) ?? '',
    suffix: (j['suffix'] as String?) ?? '',
    nextSequence: _i(j['next_sequence'], 1),
    separator: (j['separator'] as String?) ?? '-',
  );
}

class ApiKeyItem {
  const ApiKeyItem({
    required this.id,
    required this.name,
    required this.keyPrefix,
    required this.expiresAt,
    required this.isActive,
  });

  final int id;
  final String name;
  final String keyPrefix;
  final String expiresAt;
  final bool isActive;

  factory ApiKeyItem.fromJson(Map<String, dynamic> j) => ApiKeyItem(
    id: _i(j['id']),
    name: (j['name'] as String?) ?? '',
    keyPrefix: (j['key_prefix'] as String?) ?? '',
    expiresAt: (j['expires_at'] as String?) ?? '',
    isActive: _b(j['is_active'], true),
  );
}
