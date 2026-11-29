/// Variáveis de ambiente lidas em tempo de compilação com --dart-define.
///
/// Por padrão o app usa dados locais (SQLite). Para usar a API:
/// flutter run --dart-define=USE_LOCAL_DATA=false
///             --dart-define=API_BASE_URL=http://10.0.2.2:8080
///
/// API_BASE_URL é só o endereço do servidor, sem o "/api" no final (o
/// ApiClient acrescenta). 10.0.2.2 só funciona no emulador Android; em um
/// celular de verdade use o IP do computador na rede, ex.: http://192.168.0.10:8080.
enum EnvironmentEnum {
  apiBaseUrl(
    String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8080'),
  ),
  useLocalData(String.fromEnvironment('USE_LOCAL_DATA', defaultValue: 'true'));

  final String value;

  const EnvironmentEnum(this.value);
}
