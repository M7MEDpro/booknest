import 'dart:convert';

import 'package:booknest/data/repositories/repository_exceptions.dart';
import 'package:booknest/data/services/external_metadata_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('ExternalMetadataService', () {
    test('normalizes ISBN and parses OpenLibrary response', () async {
      final client = MockClient((request) async {
        expect(request.url.host, equals('openlibrary.org'));
        expect(
          request.url.queryParameters['bibkeys'],
          equals('ISBN:9780132350884'),
        );
        return http.Response(
          jsonEncode({
            'ISBN:9780132350884': {
              'title': 'Clean Code',
              'authors': [
                {'name': 'Robert C. Martin'},
              ],
              'number_of_pages': 464,
              'publish_date': '2008',
              'publishers': [
                {'name': 'Prentice Hall'},
              ],
              'subjects': [
                {'name': 'Software Engineering'},
              ],
              'cover': {
                'large': 'https://covers.openlibrary.org/b/id/12345-L.jpg',
              },
            },
          }),
          200,
        );
      });

      final service = ExternalMetadataService(client: client);
      final metadata = await service.searchByISBN('978-0-13-235088-4');

      expect(metadata.isbn, equals('9780132350884'));
      expect(metadata.title, equals('Clean Code'));
      expect(metadata.author, equals('Robert C. Martin'));
      expect(metadata.totalPages, equals(464));
      expect(metadata.genre, equals('Software Engineering'));
      expect(metadata.publicationYear, equals(2008));
      expect(
        metadata.coverUrl,
        equals('https://covers.openlibrary.org/b/id/12345-L.jpg'),
      );
    });

    test('falls back to Google Books when OpenLibrary misses', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'openlibrary.org') {
          return http.Response('{}', 200);
        }
        return http.Response(
          jsonEncode({
            'items': [
              {
                'volumeInfo': {
                  'title': 'The Pragmatic Programmer',
                  'authors': ['David Thomas', 'Andrew Hunt'],
                  'pageCount': 352,
                  'categories': ['Computers'],
                  'publisher': 'Addison-Wesley',
                  'publishedDate': '2019-09-13',
                  'imageLinks': {
                    'thumbnail': 'http://books.google.com/cover.jpg',
                  },
                },
              },
            ],
          }),
          200,
        );
      });

      final service = ExternalMetadataService(client: client);
      final metadata = await service.searchByISBN('9780135957059');

      expect(metadata.title, equals('The Pragmatic Programmer'));
      expect(metadata.author, equals('David Thomas, Andrew Hunt'));
      expect(metadata.totalPages, equals(352));
      expect(metadata.publicationYear, equals(2019));
      expect(metadata.coverUrl, startsWith('https://'));
    });

    test('throws MetadataLookupException for invalid ISBN or 404 miss', () async {
      final client = MockClient((_) async => http.Response('{}', 404));
      final service = ExternalMetadataService(client: client);

      await expectLater(
        () => service.searchByISBN('123'),
        throwsA(isA<MetadataLookupException>()),
      );
      await expectLater(
        () => service.searchByISBN('9780132350884'),
        throwsA(isA<MetadataLookupException>()),
      );
      expect(
        service.fetchCoverThumbnail('978-0132350884'),
        equals(
          'https://covers.openlibrary.org/b/isbn/9780132350884-L.jpg?default=false',
        ),
      );
    });
  });
}
