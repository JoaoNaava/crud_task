import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.repository});

  final TaskRepository? repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'CRUD de Tarefas',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        scaffoldBackgroundColor: const Color(0xFFF6F8FA),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: TaskListPage(
        repository: repository ?? TaskRepositoryFactory.create(),
      ),
    );
  }
}

enum TaskPriority {
  baixa('Baixa'),
  media('Media'),
  alta('Alta');

  const TaskPriority(this.label);

  final String label;

  static TaskPriority fromName(String value) {
    return TaskPriority.values.firstWhere(
      (priority) => priority.name == value,
      orElse: () => TaskPriority.media,
    );
  }
}

class Task {
  const Task({
    this.id,
    required this.title,
    required this.description,
    required this.priority,
    required this.isCompleted,
    required this.createdAt,
  });

  final int? id;
  final String title;
  final String description;
  final TaskPriority priority;
  final bool isCompleted;
  final DateTime createdAt;

  Task copyWith({
    int? id,
    String? title,
    String? description,
    TaskPriority? priority,
    bool? isCompleted,
    DateTime? createdAt,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'priority': priority.name,
      'is_completed': isCompleted ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  static Task fromMap(Map<String, Object?> map) {
    return Task(
      id: map['id'] as int?,
      title: map['title'] as String,
      description: map['description'] as String,
      priority: TaskPriority.fromName(map['priority'] as String),
      isCompleted: (map['is_completed'] as int) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

abstract class TaskRepository {
  Future<List<Task>> findAll({String query = ''});
  Future<Task?> findById(int id);
  Future<Task> create(Task task);
  Future<void> update(Task task);
  Future<void> delete(int id);
}

class TaskRepositoryFactory {
  static TaskRepository create() {
    if (kIsWeb) {
      return InMemoryTaskRepository.seeded();
    }

    return SqfliteTaskRepository();
  }
}

class SqfliteTaskRepository implements TaskRepository {
  static const _databaseName = 'tasks_crud.db';
  static const _tableName = 'tasks';

  Database? _database;

  Future<Database> get _db async {
    if (_database != null) {
      return _database!;
    }

    final databasePath = await getDatabasesPath();
    final filePath = path.join(databasePath, _databaseName);
    _database = await openDatabase(
      filePath,
      version: 1,
      onCreate: (db, version) {
        return db.execute('''
          CREATE TABLE $_tableName (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            description TEXT NOT NULL,
            priority TEXT NOT NULL,
            is_completed INTEGER NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
      },
    );

    return _database!;
  }

  @override
  Future<Task> create(Task task) async {
    final db = await _db;
    final id = await db.insert(_tableName, task.toMap());
    return task.copyWith(id: id);
  }

  @override
  Future<void> delete(int id) async {
    final db = await _db;
    await db.delete(_tableName, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<Task?> findById(int id) async {
    final db = await _db;
    final rows = await db.query(
      _tableName,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return Task.fromMap(rows.first);
  }

  @override
  Future<List<Task>> findAll({String query = ''}) async {
    final db = await _db;
    final normalizedQuery = query.trim().toLowerCase();
    final rows = await db.query(
      _tableName,
      where: normalizedQuery.isEmpty
          ? null
          : 'LOWER(title) LIKE ? OR LOWER(description) LIKE ?',
      whereArgs: normalizedQuery.isEmpty
          ? null
          : ['%$normalizedQuery%', '%$normalizedQuery%'],
      orderBy: 'is_completed ASC, created_at DESC',
    );

    return rows.map(Task.fromMap).toList();
  }

  @override
  Future<void> update(Task task) async {
    final db = await _db;
    await db.update(
      _tableName,
      task.toMap(),
      where: 'id = ?',
      whereArgs: [task.id],
    );
  }
}

class InMemoryTaskRepository implements TaskRepository {
  InMemoryTaskRepository({List<Task>? initialTasks})
    : _tasks = List<Task>.from(initialTasks ?? const []) {
    for (final task in _tasks) {
      final id = task.id ?? 0;
      if (id >= _nextId) {
        _nextId = id + 1;
      }
    }
  }

  factory InMemoryTaskRepository.seeded() {
    return InMemoryTaskRepository(
      initialTasks: [
        Task(
          id: 1,
          title: 'Estudar Flutter',
          description: 'Revisar widgets, estado e navegacao',
          priority: TaskPriority.alta,
          isCompleted: false,
          createdAt: DateTime.now(),
        ),
        Task(
          id: 2,
          title: 'Organizar projeto',
          description: 'Separar pendencias e proximos passos',
          priority: TaskPriority.media,
          isCompleted: true,
          createdAt: DateTime.now(),
        ),
      ],
    );
  }

  final List<Task> _tasks;
  int _nextId = 1;

  @override
  Future<Task> create(Task task) async {
    final saved = task.copyWith(id: _nextId++);
    _tasks.add(saved);
    return saved;
  }

  @override
  Future<void> delete(int id) async {
    _tasks.removeWhere((task) => task.id == id);
  }

  @override
  Future<Task?> findById(int id) async {
    for (final task in _tasks) {
      if (task.id == id) {
        return task;
      }
    }

    return null;
  }

  @override
  Future<List<Task>> findAll({String query = ''}) async {
    final normalizedQuery = query.trim().toLowerCase();
    final results = normalizedQuery.isEmpty
        ? _tasks
        : _tasks.where((task) {
            return task.title.toLowerCase().contains(normalizedQuery) ||
                task.description.toLowerCase().contains(normalizedQuery);
          });

    return [...results]..sort((first, second) {
      if (first.isCompleted != second.isCompleted) {
        return first.isCompleted ? 1 : -1;
      }
      return second.createdAt.compareTo(first.createdAt);
    });
  }

  @override
  Future<void> update(Task task) async {
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index >= 0) {
      _tasks[index] = task;
    }
  }
}

class TaskListPage extends StatefulWidget {
  const TaskListPage({super.key, required this.repository});

  final TaskRepository repository;

  @override
  State<TaskListPage> createState() => _TaskListPageState();
}

class _TaskListPageState extends State<TaskListPage> {
  final _searchController = TextEditingController();
  List<Task> _tasks = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTasks() async {
    setState(() => _isLoading = true);
    final tasks = await widget.repository.findAll(
      query: _searchController.text,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _tasks = tasks;
      _isLoading = false;
    });
  }

  Future<void> _openForm({Task? task}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TaskFormPage(repository: widget.repository, task: task),
      ),
    );

    if (saved == true) {
      await _loadTasks();
    }
  }

  Future<void> _toggleCompleted(Task task, bool? value) async {
    await widget.repository.update(task.copyWith(isCompleted: value ?? false));
    await _loadTasks();
  }

  Future<void> _deleteTask(Task task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir tarefa'),
        content: Text('Deseja excluir "${task.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmed != true || task.id == null) {
      return;
    }

    await widget.repository.delete(task.id!);
    await _loadTasks();

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tarefa excluida com sucesso.')),
    );
  }

  Future<void> _openFindByIdDialog() async {
    var searchedIdText = '';

    final task = await showDialog<Task?>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Listar por ID'),
          content: TextField(
            autofocus: true,
            keyboardType: TextInputType.number,
            onChanged: (value) => searchedIdText = value.trim(),
            decoration: const InputDecoration(
              labelText: 'ID da tarefa',
              prefixIcon: Icon(Icons.tag),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                final id = int.tryParse(searchedIdText);
                if (id == null) {
                  Navigator.of(context).pop();
                  return;
                }

                final result = await widget.repository.findById(id);
                if (context.mounted) {
                  Navigator.of(context).pop(result);
                }
              },
              child: const Text('Buscar'),
            ),
          ],
        );
      },
    );

    if (!mounted) {
      return;
    }

    if (task == null) {
      if (searchedIdText.isEmpty) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nenhuma tarefa encontrada para esse ID.'),
        ),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Tarefa #${task.id}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(task.title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(task.description),
            const SizedBox(height: 8),
            Text('Prioridade: ${task.priority.label}'),
            Text('Status: ${task.isCompleted ? 'Concluida' : 'Pendente'}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fechar'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              _openForm(task: task);
            },
            child: const Text('Editar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tarefas'),
        actions: [
          IconButton(
            onPressed: _openFindByIdDialog,
            tooltip: 'Listar por ID',
            icon: const Icon(Icons.manage_search),
          ),
          IconButton(
            onPressed: _loadTasks,
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  labelText: 'Buscar tarefa',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (_) => _loadTasks(),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _TaskList(
                        tasks: _tasks,
                        onCompletedChanged: _toggleCompleted,
                        onEdit: (task) => _openForm(task: task),
                        onDelete: _deleteTask,
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Nova'),
      ),
    );
  }
}

class _TaskList extends StatelessWidget {
  const _TaskList({
    required this.tasks,
    required this.onCompletedChanged,
    required this.onEdit,
    required this.onDelete,
  });

  final List<Task> tasks;
  final void Function(Task task, bool? value) onCompletedChanged;
  final ValueChanged<Task> onEdit;
  final ValueChanged<Task> onDelete;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return const Center(child: Text('Nenhuma tarefa encontrada.'));
    }

    return ListView.separated(
      itemCount: tasks.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final task = tasks[index];
        return Card(
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          child: CheckboxListTile(
            value: task.isCompleted,
            onChanged: (value) => onCompletedChanged(task, value),
            title: Text(
              task.title,
              style: TextStyle(
                decoration: task.isCompleted
                    ? TextDecoration.lineThrough
                    : null,
              ),
            ),
            subtitle: Text(
              '${task.description}\n'
              'Prioridade: ${task.priority.label} - '
              '${task.isCompleted ? 'Concluida' : 'Pendente'}',
            ),
            secondary: Wrap(
              spacing: 4,
              children: [
                IconButton(
                  onPressed: () => onEdit(task),
                  tooltip: 'Editar',
                  icon: const Icon(Icons.edit),
                ),
                IconButton(
                  onPressed: () => onDelete(task),
                  tooltip: 'Excluir',
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            isThreeLine: true,
            controlAffinity: ListTileControlAffinity.leading,
          ),
        );
      },
    );
  }
}

class TaskFormPage extends StatefulWidget {
  const TaskFormPage({super.key, required this.repository, this.task});

  final TaskRepository repository;
  final Task? task;

  @override
  State<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends State<TaskFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late TaskPriority _priority;
  late bool _isCompleted;
  bool _isSaving = false;

  bool get _isEditing => widget.task != null;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _titleController = TextEditingController(text: task?.title ?? '');
    _descriptionController = TextEditingController(
      text: task?.description ?? '',
    );
    _priority = task?.priority ?? TaskPriority.media;
    _isCompleted = task?.isCompleted ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSaving = true);

    final task = Task(
      id: widget.task?.id,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      priority: _priority,
      isCompleted: _isCompleted,
      createdAt: widget.task?.createdAt ?? DateTime.now(),
    );

    if (_isEditing) {
      await widget.repository.update(task);
    } else {
      await widget.repository.create(task);
    }

    if (!mounted) {
      return;
    }

    setState(() => _isSaving = false);
    Navigator.of(context).pop(true);
  }

  String? _requiredText(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Campo obrigatorio.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Editar tarefa' : 'Nova tarefa')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Titulo',
                  prefixIcon: Icon(Icons.task_alt),
                ),
                textInputAction: TextInputAction.next,
                validator: _requiredText,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Descricao',
                  prefixIcon: Icon(Icons.notes),
                ),
                minLines: 3,
                maxLines: 5,
                validator: _requiredText,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<TaskPriority>(
                initialValue: _priority,
                decoration: const InputDecoration(
                  labelText: 'Prioridade',
                  prefixIcon: Icon(Icons.flag_outlined),
                ),
                items: TaskPriority.values
                    .map(
                      (priority) => DropdownMenuItem(
                        value: priority,
                        child: Text(priority.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _priority = value);
                  }
                },
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: _isCompleted,
                onChanged: (value) {
                  setState(() => _isCompleted = value ?? false);
                },
                title: const Text('Tarefa concluida'),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: _isSaving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(_isEditing ? 'Salvar alteracoes' : 'Cadastrar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
