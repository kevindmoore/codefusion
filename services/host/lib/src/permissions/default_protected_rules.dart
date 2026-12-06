/// Tool rules CodeFusion refuses without offering a prompt, seeded into
/// `~/.codefusion/permissions.json` the first time the Host runs. They cover
/// destroying data, disks or history, piping downloads into a shell, and
/// reading credentials. Edit that file to change the list; this constant is
/// only the starting point.
const defaultProtectedRules = <String>[
  // Deleting home, root, the Claude config or a repository's history.
  'Bash(rm -rf /)',
  'Bash(rm -rf /*)',
  'Bash(rm -rf ~)',
  'Bash(rm -rf ~/*)',
  'Bash(rm -rf \$HOME)',
  'Bash(rm -rf ~/.claude)',
  'Bash(rm -rf ~/.claude/*)',
  'Bash(rm -rf .git)',
  // Writing raw disks or reformatting them.
  'Bash(dd if=* of=/dev/*)',
  'Bash(* > /dev/disk*)',
  'Bash(* > /dev/sd*)',
  'Bash(mkfs*)',
  // Opening every file to everyone.
  'Bash(chmod -R 777 /)',
  'Bash(chmod -R 777 ~)',
  'Bash(chmod -R 777 \$HOME)',
  // Rewriting shared history.
  'Bash(git push --force * main)',
  'Bash(git push --force * master)',
  'Bash(git push -f * main)',
  'Bash(git push -f * master)',
  // Running a downloaded script.
  'Bash(curl * | sh)',
  'Bash(curl * | bash)',
  'Bash(curl * | zsh)',
  'Bash(wget * | sh)',
  'Bash(wget * | bash)',
  'Bash(wget * | zsh)',
  // Reading secrets.
  'Bash(cat ~/.claude/.env)',
  'Bash(cat ~/.claude/.env.*)',
  'Bash(head ~/.claude/.env)',
  'Bash(tail ~/.claude/.env)',
  'Bash(less ~/.claude/.env)',
  'Bash(grep * ~/.claude/.env)',
  'Bash(rg * ~/.claude/.env)',
  'Bash(sed * ~/.claude/.env)',
  'Bash(awk * ~/.claude/.env)',
  'Bash(od ~/.claude/.env)',
  'Bash(xxd ~/.claude/.env)',
  'Read(~/.ssh/id_*)',
  'Read(~/.ssh/*_rsa)',
  'Read(~/.ssh/*_ed25519)',
  'Read(~/.aws/credentials)',
  'Read(~/.gnupg/private*)',
  // Changing the operating system.
  'Edit(/System/**)',
  'Edit(/bin/**)',
  'Edit(/sbin/**)',
  'Edit(/etc/**)',
  'Edit(/usr/**)',
];
