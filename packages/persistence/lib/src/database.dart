import 'dart:convert';

import 'package:core/core.dart' as model;
import 'package:drift/drift.dart';

part 'database.g.dart';

class Projects extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get rootPath => text().unique()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  BoolColumn get isCollapsed => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  BoolColumn get isLater => boolean().withDefault(const Constant(false))();
  TextColumn get preferredProvider => text().nullable()();
  TextColumn get preferredModel => text().nullable()();
  TextColumn get preferredExternalEditor => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Conversations extends Table {
  TextColumn get id => text()();
  TextColumn get projectId =>
      text().references(Projects, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  TextColumn get provider => text()();
  TextColumn get modelName => text().nullable()();
  TextColumn get effort => text().nullable()();
  TextColumn get nativeSessionId => text().nullable()();
  TextColumn get worktreePath => text().nullable()();
  TextColumn get status => text()();
  BoolColumn get isHidden => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  BoolColumn get lifeosEnabled =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class RunnerConfigs extends Table {
  TextColumn get id => text()();
  TextColumn get projectId =>
      text().references(Projects, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get executable => text()();
  TextColumn get argumentsJson => text().withDefault(const Constant('[]'))();
  TextColumn get workingDirectory => text().nullable()();
  TextColumn get environmentJson => text().withDefault(const Constant('{}'))();
  TextColumn get moduleId => text().withDefault(const Constant('custom'))();
  IntColumn get timeoutSeconds => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class WorkspaceLayouts extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get layoutJson => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class MemoryEntries extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text().nullable()();
  TextColumn get scope => text()();
  TextColumn get title => text()();
  TextColumn get content => text()();
  TextColumn get source => text().withDefault(const Constant('codefusion'))();
  IntColumn get version => integer().withDefault(const Constant(1))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class PairedDevices extends Table {
  TextColumn get id => text()();
  TextColumn get deviceName => text()();
  TextColumn get publicKeyB64 => text()();
  DateTimeColumn get pairedAt => dateTime()();
  DateTimeColumn get revokedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class ConversationMessages extends Table {
  TextColumn get id => text()();
  TextColumn get conversationId =>
      text().references(Conversations, #id, onDelete: KeyAction.cascade)();
  TextColumn get role => text()();
  TextColumn get content => text()();
  TextColumn get toolDetails => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    Projects,
    Conversations,
    RunnerConfigs,
    WorkspaceLayouts,
    MemoryEntries,
    PairedDevices,
    ConversationMessages,
  ],
)
class CodeFusionDatabase extends _$CodeFusionDatabase {
  CodeFusionDatabase(super.e);

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(conversationMessages);
      }
      if (from < 3) {
        await m.addColumn(conversations, conversations.effort);
      }
      if (from < 4) {
        await m.addColumn(projects, projects.isArchived);
      }
      if (from < 5) {
        await m.addColumn(projects, projects.isLater);
      }
    },
  );

  Future<List<model.Project>> listProjects() async {
    final rows =
        await (select(projects)..orderBy([
              (t) => OrderingTerm.desc(t.isFavorite),
              (t) => OrderingTerm.asc(t.name),
            ]))
            .get();
    return rows.map(_toProject).toList();
  }

  Future<void> upsertProject(model.Project p) async {
    await into(projects).insertOnConflictUpdate(
      ProjectsCompanion(
        id: Value(p.id),
        name: Value(p.name),
        rootPath: Value(p.rootPath),
        isFavorite: Value(p.isFavorite),
        isCollapsed: Value(p.isCollapsed),
        isArchived: Value(p.isArchived),
        isLater: Value(p.isLater),
        preferredProvider: Value(p.preferredProvider),
        preferredModel: Value(p.preferredModel),
        preferredExternalEditor: Value(p.preferredExternalEditor),
        createdAt: Value(p.createdAt),
        updatedAt: Value(p.updatedAt),
      ),
    );
  }

  Future<int> deleteProject(String id) =>
      (delete(projects)..where((t) => t.id.equals(id))).go();

  Future<List<model.Conversation>> listConversations(String projectId) async {
    final rows =
        await (select(conversations)
              ..where((t) => t.projectId.equals(projectId))
              ..orderBy([
                (t) => OrderingTerm.desc(t.isPinned),
                (t) => OrderingTerm.asc(t.createdAt),
                (t) => OrderingTerm.asc(t.id),
              ]))
            .get();
    return rows.map(_toConversation).toList();
  }

  Future<model.Conversation?> getConversation(String id) async {
    final row = await (select(
      conversations,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _toConversation(row);
  }

  Future<void> upsertConversation(model.Conversation c) async {
    await into(conversations).insertOnConflictUpdate(
      ConversationsCompanion(
        id: Value(c.id),
        projectId: Value(c.projectId),
        title: Value(c.title),
        provider: Value(c.provider.name),
        modelName: Value(c.model),
        effort: Value(c.effort),
        nativeSessionId: Value(c.nativeSessionId),
        worktreePath: Value(c.worktreePath),
        status: Value(c.status.name),
        isHidden: Value(c.isHidden),
        isArchived: Value(c.isArchived),
        isPinned: Value(c.isPinned),
        lifeosEnabled: Value(c.lifeosEnabled),
        createdAt: Value(c.createdAt),
        updatedAt: Value(c.updatedAt),
      ),
    );
  }

  Future<int> deleteConversation(String id) =>
      (delete(conversations)..where((t) => t.id.equals(id))).go();

  /// Conversations whose last turn was still running (or waiting for a
  /// permission answer) — after a Host restart, those turns are gone.
  Future<List<String>> staleWorkingConversationIds() async {
    final rows =
        await (select(conversations)..where(
              (t) =>
                  t.status.equals(model.ConversationStatus.working.name) |
                  t.status.equals(
                    model.ConversationStatus.waitingForPermission.name,
                  ),
            ))
            .get();
    return [for (final r in rows) r.id];
  }

  Future<int> resetStaleWorkingConversations() {
    return (update(conversations)..where(
          (t) =>
              t.status.equals(model.ConversationStatus.working.name) |
              t.status.equals(
                model.ConversationStatus.waitingForPermission.name,
              ),
        ))
        .write(
          ConversationsCompanion(
            status: Value(model.ConversationStatus.idle.name),
          ),
        );
  }

  Future<String?> getLayoutJson(String id) async {
    final row = await (select(
      workspaceLayouts,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row?.layoutJson;
  }

  Future<void> saveLayoutJson({
    required String id,
    required String name,
    required String layoutJson,
    String? projectId,
  }) async {
    await into(workspaceLayouts).insertOnConflictUpdate(
      WorkspaceLayoutsCompanion(
        id: Value(id),
        projectId: Value(projectId),
        name: Value(name),
        layoutJson: Value(layoutJson),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<List<model.MemoryEntry>> listMemory({String? projectId}) async {
    final query = select(memoryEntries)
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
    if (projectId != null) {
      query.where((t) => t.projectId.equals(projectId) | t.projectId.isNull());
    }
    final rows = await query.get();
    return rows.map(_toMemory).toList();
  }

  Future<void> upsertMemory(model.MemoryEntry m) async {
    await into(memoryEntries).insertOnConflictUpdate(
      MemoryEntriesCompanion(
        id: Value(m.id),
        projectId: Value(m.projectId),
        scope: Value(m.scope.name),
        title: Value(m.title),
        content: Value(m.content),
        source: Value(m.source),
        version: Value(m.version),
        updatedAt: Value(m.updatedAt),
      ),
    );
  }

  Future<int> deleteMemory(String id) =>
      (delete(memoryEntries)..where((t) => t.id.equals(id))).go();

  Future<List<model.PairedDevice>> listPairedDevices() async {
    final rows = await select(pairedDevices).get();
    return rows
        .map(
          (r) => model.PairedDevice(
            id: r.id,
            deviceName: r.deviceName,
            publicKeyB64: r.publicKeyB64,
            pairedAt: r.pairedAt,
            revokedAt: r.revokedAt,
          ),
        )
        .toList();
  }

  Future<void> upsertPairedDevice(model.PairedDevice d) async {
    await into(pairedDevices).insertOnConflictUpdate(
      PairedDevicesCompanion(
        id: Value(d.id),
        deviceName: Value(d.deviceName),
        publicKeyB64: Value(d.publicKeyB64),
        pairedAt: Value(d.pairedAt),
        revokedAt: Value(d.revokedAt),
      ),
    );
  }

  Future<void> revokePairedDevice(String id) async {
    await (update(pairedDevices)..where((t) => t.id.equals(id))).write(
      PairedDevicesCompanion(revokedAt: Value(DateTime.now().toUtc())),
    );
  }

  Future<List<model.ConversationMessage>> listMessages(
    String conversationId,
  ) async {
    final rows =
        await (select(conversationMessages)
              ..where((t) => t.conversationId.equals(conversationId))
              ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
            .get();
    return rows
        .map(
          (r) => model.ConversationMessage(
            id: r.id,
            conversationId: r.conversationId,
            role: r.role,
            text: r.content,
            toolDetails: r.toolDetails,
            createdAt: r.createdAt,
          ),
        )
        .toList();
  }

  Future<void> appendMessage(model.ConversationMessage msg) async {
    await into(conversationMessages).insertOnConflictUpdate(
      ConversationMessagesCompanion(
        id: Value(msg.id),
        conversationId: Value(msg.conversationId),
        role: Value(msg.role),
        content: Value(msg.text),
        toolDetails: Value(msg.toolDetails),
        createdAt: Value(msg.createdAt),
      ),
    );
  }

  Future<void> updateConversationSession(
    String conversationId, {
    String? nativeSessionId,
    model.ConversationStatus? status,
  }) async {
    await (update(
      conversations,
    )..where((t) => t.id.equals(conversationId))).write(
      ConversationsCompanion(
        nativeSessionId: nativeSessionId != null
            ? Value(nativeSessionId)
            : const Value.absent(),
        status: status != null ? Value(status.name) : const Value.absent(),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<List<model.MemoryEntry>> retrieveRelevantMemory({
    required String query,
    String? projectId,
    int limit = 6,
  }) async {
    final all = await listMemory(projectId: projectId);
    final tokens = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.length > 2)
        .toSet();
    if (tokens.isEmpty) return all.take(limit).toList();

    final scored = <(model.MemoryEntry, int)>[];
    for (final entry in all) {
      final haystack = '${entry.title} ${entry.content}'.toLowerCase();
      var score = entry.projectId == projectId ? 2 : 0;
      for (final token in tokens) {
        if (haystack.contains(token)) score += 3;
      }
      if (score > 0) scored.add((entry, score));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(limit).map((e) => e.$1).toList();
  }

  Future<List<model.RunnerConfig>> listRunners(String projectId) async {
    final rows = await (select(
      runnerConfigs,
    )..where((t) => t.projectId.equals(projectId))).get();
    return rows.map(_toRunner).toList();
  }

  Future<void> upsertRunner(model.RunnerConfig r) async {
    await into(runnerConfigs).insertOnConflictUpdate(
      RunnerConfigsCompanion(
        id: Value(r.id),
        projectId: Value(r.projectId),
        name: Value(r.name),
        executable: Value(r.executable),
        argumentsJson: Value(jsonEncode(r.arguments)),
        workingDirectory: Value(r.workingDirectory),
        environmentJson: Value(jsonEncode(r.environment)),
        moduleId: Value(r.moduleId),
        timeoutSeconds: Value(r.timeoutSeconds),
      ),
    );
  }

  Future<void> deleteRunner(String id) async {
    await (delete(runnerConfigs)..where((t) => t.id.equals(id))).go();
  }

  model.Project _toProject(Project row) => model.Project(
    id: row.id,
    name: row.name,
    rootPath: row.rootPath,
    isFavorite: row.isFavorite,
    isCollapsed: row.isCollapsed,
    isArchived: row.isArchived,
    isLater: row.isLater,
    preferredProvider: row.preferredProvider,
    preferredModel: row.preferredModel,
    preferredExternalEditor: row.preferredExternalEditor,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  model.Conversation _toConversation(Conversation row) => model.Conversation(
    id: row.id,
    projectId: row.projectId,
    title: row.title,
    provider: model.ProviderKind.values.byName(row.provider),
    model: row.modelName,
    effort: row.effort,
    nativeSessionId: row.nativeSessionId,
    worktreePath: row.worktreePath,
    status: model.ConversationStatus.values.byName(row.status),
    isHidden: row.isHidden,
    isArchived: row.isArchived,
    isPinned: row.isPinned,
    lifeosEnabled: row.lifeosEnabled,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  model.RunnerConfig _toRunner(RunnerConfig row) => model.RunnerConfig(
    id: row.id,
    projectId: row.projectId,
    name: row.name,
    executable: row.executable,
    arguments: (jsonDecode(row.argumentsJson) as List).cast<String>(),
    workingDirectory: row.workingDirectory,
    environment: (jsonDecode(row.environmentJson) as Map)
        .cast<String, String>(),
    moduleId: row.moduleId,
    timeoutSeconds: row.timeoutSeconds,
  );

  model.MemoryEntry _toMemory(MemoryEntry row) => model.MemoryEntry(
    id: row.id,
    projectId: row.projectId,
    scope: model.MemoryScope.values.byName(row.scope),
    title: row.title,
    content: row.content,
    source: row.source,
    version: row.version,
    updatedAt: row.updatedAt,
  );
}
