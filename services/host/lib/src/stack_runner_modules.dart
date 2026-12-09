import 'package:core/core.dart';

/// Runners for web and backend stacks: Node.js scripts, Docker Compose,
/// Python, Go, Rust and Java/Kotlin. Their fields are turned into a command
/// by [RunnerPresets]; the keys here must match the ones it reads.
abstract final class StackRunnerModules {
  static const all = [_node, _dockerCompose, _python, _go, _rust, _jvm];

  static const _workingDirectory = ModuleFieldSchema(
    key: 'workingDirectory',
    label: 'Working Directory (blank = project folder)',
    type: ModuleFieldType.directoryPath,
  );

  static const _environment = ModuleFieldSchema(
    key: 'environment',
    label: 'Environment (NAME=value …)',
    type: ModuleFieldType.argumentList,
  );

  static const _port = ModuleFieldSchema(
    key: 'port',
    label: 'Port (optional; set as PORT and put in place of {port})',
    type: ModuleFieldType.number,
  );

  static const _node = DevelopmentModuleDefinition(
    id: RunnerPresets.node,
    name: 'Node.js Script (npm, pnpm, yarn, bun)',
    description:
        'Runs a script from package.json, such as dev or start: Vite, '
        'Next.js, Express, NestJS and the like.',
    supportedActions: ['run', 'stop', 'restart'],
    fields: [
      ModuleFieldSchema(
        key: 'packageManager',
        label: 'Package Manager',
        type: ModuleFieldType.select,
        defaultValue: 'npm',
        options: ['npm', 'pnpm', 'yarn', 'bun'],
      ),
      ModuleFieldSchema(
        key: 'script',
        label: 'Script (from package.json)',
        type: ModuleFieldType.text,
        defaultValue: 'dev',
        required: true,
      ),
      ModuleFieldSchema(
        key: 'arguments',
        label: 'Extra Arguments for the Script',
        type: ModuleFieldType.argumentList,
      ),
      _port,
      _workingDirectory,
      _environment,
    ],
  );

  static const _dockerCompose = DevelopmentModuleDefinition(
    id: RunnerPresets.dockerCompose,
    name: 'Docker Compose',
    description:
        'Starts the services in a compose file (docker compose up) and stops '
        'them when the runner stops.',
    supportedActions: ['run', 'stop', 'restart'],
    fields: [
      ModuleFieldSchema(
        key: 'composeFile',
        label: 'Compose File (blank = compose.yaml in the folder)',
        type: ModuleFieldType.filePath,
      ),
      ModuleFieldSchema(
        key: 'services',
        label: 'Services (blank = all)',
        type: ModuleFieldType.argumentList,
      ),
      ModuleFieldSchema(
        key: 'rebuild',
        label: 'Rebuild images before starting',
        type: ModuleFieldType.boolean,
        defaultValue: 'false',
      ),
      _workingDirectory,
      _environment,
    ],
  );

  static const _python = DevelopmentModuleDefinition(
    id: RunnerPresets.python,
    name: 'Python',
    description:
        'Runs a Python script or module: Django, FastAPI, Flask and the '
        'like. For a virtual environment, set the interpreter to '
        '.venv/bin/python.',
    supportedActions: ['run', 'stop', 'restart'],
    fields: [
      ModuleFieldSchema(
        key: 'interpreter',
        label: 'Interpreter',
        type: ModuleFieldType.text,
        defaultValue: 'python3',
        required: true,
      ),
      ModuleFieldSchema(
        key: 'arguments',
        label: 'Script and Arguments (e.g. manage.py runserver {port})',
        type: ModuleFieldType.argumentList,
        defaultValue: 'app.py',
        required: true,
      ),
      _port,
      _workingDirectory,
      _environment,
    ],
  );

  static const _go = DevelopmentModuleDefinition(
    id: RunnerPresets.go,
    name: 'Go',
    description: 'Builds and runs a Go program (go run).',
    supportedActions: ['run', 'stop', 'restart'],
    fields: [
      ModuleFieldSchema(
        key: 'package',
        label: 'Package (e.g. . or ./cmd/server)',
        type: ModuleFieldType.text,
        defaultValue: '.',
        required: true,
      ),
      ModuleFieldSchema(
        key: 'arguments',
        label: 'Program Arguments',
        type: ModuleFieldType.argumentList,
      ),
      _port,
      _workingDirectory,
      _environment,
    ],
  );

  static const _rust = DevelopmentModuleDefinition(
    id: RunnerPresets.rust,
    name: 'Rust (Cargo)',
    description: 'Builds and runs a Rust program (cargo run).',
    supportedActions: ['run', 'stop', 'restart'],
    fields: [
      ModuleFieldSchema(
        key: 'binary',
        label: 'Binary (blank = the default one)',
        type: ModuleFieldType.text,
      ),
      ModuleFieldSchema(
        key: 'release',
        label: 'Release build',
        type: ModuleFieldType.boolean,
        defaultValue: 'false',
      ),
      ModuleFieldSchema(
        key: 'arguments',
        label: 'Program Arguments',
        type: ModuleFieldType.argumentList,
      ),
      _port,
      _workingDirectory,
      _environment,
    ],
  );

  static const _jvm = DevelopmentModuleDefinition(
    id: RunnerPresets.jvm,
    name: 'Java / Kotlin (Gradle or Maven)',
    description:
        'Runs a Gradle task or Maven goal, such as bootRun for Spring Boot '
        'or run for a Ktor or plain application.',
    supportedActions: ['run', 'stop', 'restart'],
    fields: [
      ModuleFieldSchema(
        key: 'tool',
        label: 'Build Tool',
        type: ModuleFieldType.select,
        defaultValue: './gradlew',
        options: ['./gradlew', 'gradle', './mvnw', 'mvn'],
      ),
      ModuleFieldSchema(
        key: 'tasks',
        label: 'Tasks / Goals (e.g. bootRun, run, spring-boot:run)',
        type: ModuleFieldType.argumentList,
        defaultValue: 'bootRun',
        required: true,
      ),
      _workingDirectory,
      _environment,
    ],
  );
}
