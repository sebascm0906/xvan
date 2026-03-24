
// Fields needed by CustomersList + CustomerDetailScreen
const List<String> kCustomerFields = [
  // list header
  "id", "name", "group_id", "email", "mobile", "avatar_128",

  // map/location
  "latitude", "longitude",

  // address & compliance
  "region_sa",
  "national_address_additional_number",
  "street", "street2", "zip",
  "l10n_sa_edi_building_number",

  // business/owner
  "commercial_name", "owner_name", "owner_mobile", "vat",

  // KYC
  "kyc_missing_fields", "kyc_missing_fields_ar",

  // base64 single-record attachments (detail screen uses them)
  "vat_attachment", "vat_attachment_filename",
  "ct_attachment", "ct_attachment_filename",
  "national_address_attachment", "national_address_attachment_filename",
  "municipal_license_attachment", "municipal_license_attachment_filename",
  "owner_id_document_attachment",

  "owner_id_document_attachment_filename",
  "approved_by_coach",




];