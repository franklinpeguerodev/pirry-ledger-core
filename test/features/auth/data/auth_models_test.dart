import 'package:flutter_test/flutter_test.dart';
import 'package:pirry_ledger_core/features/auth/data/auth_models.dart';

void main() {
  test('Lee la sucursal del contrato actual de sesión', () {
    final me = MeResponse.fromJson({
      'name': 'Operador',
      'email': 'operador@example.com',
      'role': 'Standard',
      'branchId': 'sucursal-1',
    });
    expect(me.branchId, 'sucursal-1');
    expect(me.role, 'Standard');
  });

  test('Acepta respuestas anteriores sin sucursal', () {
    final me = MeResponse.fromJson({
      'name': 'Administrador',
      'email': 'admin@example.com',
      'role': 'Administrator',
    });
    expect(me.branchId, isNull);
    expect(me.role, 'Administrator');
  });
}
