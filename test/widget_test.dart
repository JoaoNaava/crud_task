import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';

void main() {
  testWidgets('cria, edita, conclui e exclui uma tarefa', (
    WidgetTester tester,
  ) async {
    final repository = InMemoryTaskRepository();

    await tester.pumpWidget(MyApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Nenhuma tarefa encontrada.'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Estudar Flutter');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Criar CRUD de tarefas',
    );
    await tester.tap(find.text('Cadastrar'));
    await tester.pumpAndSettle();

    expect(find.text('Estudar Flutter'), findsOneWidget);
    expect(find.textContaining('Criar CRUD de tarefas'), findsOneWidget);
    expect(find.textContaining('Pendente'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.manage_search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '1');
    await tester.tap(find.text('Buscar'));
    await tester.pumpAndSettle();

    expect(find.text('Tarefa #1'), findsOneWidget);
    expect(find.text('Estudar Flutter'), findsWidgets);

    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Revisar Flutter');
    await tester.tap(find.text('Salvar alteracoes'));
    await tester.pumpAndSettle();

    expect(find.text('Revisar Flutter'), findsOneWidget);
    expect(find.text('Estudar Flutter'), findsNothing);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Concluida'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();

    expect(find.text('Nenhuma tarefa encontrada.'), findsOneWidget);
  });
}
