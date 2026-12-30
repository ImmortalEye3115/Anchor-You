import 'package:anchor/core/storage/preferences_repository.dart';
import 'package:anchor/features/notes/presentation/widgets/note_attachments_strip.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockPreferences extends Mock implements PreferencesRepository {}

void main() {
  test('adding a file opens the media, also before the choice is read', () {
    final preferences = _MockPreferences();
    when(preferences.getMediaFolded).thenAnswer((_) async => true);
    when(() => preferences.setMediaFolded(any())).thenAnswer((_) async {});
    final container = ProviderContainer(
      overrides: [
        preferencesRepositoryProvider.overrideWithValue(preferences),
      ],
    );
    addTearDown(container.dispose);
    container.listen(isMediaFoldedProvider, (_, _) {});
    return container
        .read(isMediaFoldedProvider.notifier)
        .unfold()
        .then((_) => Future<void>.delayed(Duration.zero))
        .then((_) {
          expect(container.read(isMediaFoldedProvider), isFalse);
          verify(() => preferences.setMediaFolded(false)).called(1);
        });
  });
}
