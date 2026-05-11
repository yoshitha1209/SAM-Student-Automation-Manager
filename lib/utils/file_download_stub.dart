/// Stub for non-web platforms.
void downloadFile(List<int> bytes, String fileName, String mimeType) {
  // No-op on mobile/desktop without firebase_storage or path_provider
}
