class Book {
  final String id;
  final String name;
  final String displayName;
  final int totalDays;
  final bool isActive;
  final String? backgroundImage;

  const Book({
    required this.id,
    required this.name,
    required this.displayName,
    required this.totalDays,
    this.isActive = true,
    this.backgroundImage,
  });

  static const List<Book> availableBooks = [
    Book(
      id: 'bhagavatam',
      name: 'bhagavatam',
      displayName: 'Bhagavatam',
      totalDays: 7,
      isActive: true,
      backgroundImage: 'assets/images/bagawatham.jpg',
    ),
    Book(
      id: 'ramayanam',
      name: 'ramayanam',
      displayName: 'Ramayanam',
      totalDays: 9,
      isActive: false,
    ),
    Book(
      id: 'sivapuranam',
      name: 'sivapuranam',
      displayName: 'Sivapuranam',
      totalDays: 11,
      isActive: false,
    ),
  ];

  static List<Book> getActiveBooks() {
    return availableBooks.where((book) => book.isActive).toList();
  }

  /// Resolves a [Book] by [bookId], returning a safe fallback for unknown IDs.
  static Book resolveById(String bookId) {
    return availableBooks.firstWhere(
      (b) => b.id == bookId,
      orElse: () => Book(
        id: bookId,
        name: bookId,
        displayName: bookId,
        totalDays: 7,
        isActive: false,
      ),
    );
  }
}
