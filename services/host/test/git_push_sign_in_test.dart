import 'package:codefusion_host/src/git_engine.dart';
import 'package:test/test.dart';

void main() {
  test('recognises git and GitHub sign-in failures', () {
    for (final message in [
      "remote: Invalid username or token. Password authentication is not "
          "supported for Git operations.\nfatal: Authentication failed for "
          "'https://github.com/a/b.git/'",
      "fatal: could not read Username for 'https://github.com': terminal "
          'prompts disabled',
      "fatal: could not read Password for 'https://x@github.com': No such "
          'device or address',
    ]) {
      expect(GitEngine.isSignInFailure(message), isTrue, reason: message);
    }
  });

  test('other push failures get no sign-in hint', () {
    expect(
      GitEngine.isSignInFailure(
        ' ! [rejected]        main -> main (fetch first)\n'
        "error: failed to push some refs to 'https://github.com/a/b.git'",
      ),
      isFalse,
    );
  });
}
