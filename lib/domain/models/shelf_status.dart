/// Reading shelf status classification for books in a personal library.
enum ShelfStatus {
  /// Book queued to be read in the future.
  wantToRead(
    dbValue: 'WANT_TO_READ',
    displayLabel: 'Want to Read',
  ),

  /// Book actively being read.
  currentlyReading(
    dbValue: 'CURRENTLY_READING',
    displayLabel: 'Currently Reading',
  ),

  /// Book finished to the final page.
  completed(
    dbValue: 'COMPLETED',
    displayLabel: 'Completed',
  );

  /// Creates a [ShelfStatus] mapping between database and UI labels.
  const ShelfStatus({
    required this.dbValue,
    required this.displayLabel,
  });

  /// Database string value stored in Supabase and Hive.
  final String dbValue;

  /// Human-readable label shown in chips, tabs, and shelf headers.
  final String displayLabel;

  /// Resolves a [ShelfStatus] from its persisted [dbValue].
  ///
  /// Defaults to [ShelfStatus.wantToRead] when [value] does not match a known
  /// status code.
  static ShelfStatus fromDbValue(String? value) {
    for (final status in ShelfStatus.values) {
      if (status.dbValue == value) {
        return status;
      }
    }
    return ShelfStatus.wantToRead;
  }
}
