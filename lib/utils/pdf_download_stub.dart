/// Stub for non-web platforms — download not supported without Firebase Storage.
void downloadPdf(List<int> bytes, String fileName) {
  // No-op on mobile/desktop (would need firebase_storage or path_provider)
}
