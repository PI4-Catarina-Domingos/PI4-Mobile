const List<String> schemaSQL = [
  '''
  CREATE TABLE medicos (
    id INTEGER PRIMARY KEY,
    nome TEXT NOT NULL,
    cedula TEXT NOT NULL,
    email TEXT NOT NULL,
    telefone TEXT NOT NULL,
    ativo INTEGER NOT NULL,
    criado_em TEXT NOT NULL,
    atualizado_em TEXT NOT NULL
  )
  ''',
  '''
  CREATE TABLE clientes (
    id INTEGER PRIMARY KEY,
    tipo_cliente TEXT NOT NULL,
    medico_id INTEGER,
    nome TEXT NOT NULL,
    nif TEXT NOT NULL,
    email TEXT NOT NULL,
    telefone TEXT NOT NULL,
    morada TEXT,
    ativo INTEGER NOT NULL,
    criado_em TEXT NOT NULL,
    atualizado_em TEXT NOT NULL,
    FOREIGN KEY (medico_id) REFERENCES medicos(id)
  )
  ''',
  '''
  CREATE TABLE medico_cliente (
    medico_id INTEGER NOT NULL,
    cliente_id INTEGER NOT NULL,
    atualizado_em TEXT NOT NULL,
    PRIMARY KEY (medico_id, cliente_id),
    FOREIGN KEY (medico_id) REFERENCES medicos(id),
    FOREIGN KEY (cliente_id) REFERENCES clientes(id)
  )
  ''',
  '''
  CREATE TABLE utilizadores (
    id INTEGER PRIMARY KEY,
    cliente_id INTEGER,
    nome TEXT NOT NULL,
    email TEXT NOT NULL,
    perfil TEXT NOT NULL,
    permissao_rececionista INTEGER,
    ativo INTEGER NOT NULL,
    criado_em TEXT NOT NULL,
    atualizado_em TEXT NOT NULL,
    FOREIGN KEY (cliente_id) REFERENCES clientes(id)
  )
  ''',
  '''
  CREATE TABLE materiais (
    id INTEGER PRIMARY KEY,
    nome TEXT NOT NULL,
    descricao TEXT NOT NULL,
    ativo INTEGER NOT NULL,
    criado_em TEXT NOT NULL,
    atualizado_em TEXT NOT NULL
  )
  ''',
  '''
  CREATE TABLE pacientes (
    id INTEGER PRIMARY KEY,
    codigo TEXT NOT NULL,
    nome TEXT NOT NULL,
    sexo TEXT NOT NULL,
    data_nascimento TEXT NOT NULL,
    idade INTEGER NOT NULL,
    criado_em TEXT NOT NULL,
    atualizado_em TEXT NOT NULL
  )
  ''',
  '''
  CREATE TABLE trabalhos (
    id INTEGER PRIMARY KEY,
    codigo TEXT NOT NULL,
    cliente_id INTEGER NOT NULL,
    medico_responsavel_id INTEGER NOT NULL,
    criado_por_utilizador_id INTEGER NOT NULL,
    aceite_por_utilizador_id INTEGER,
    paciente_id INTEGER NOT NULL,
    tipo_trabalho TEXT NOT NULL,
    natureza TEXT NOT NULL,
    estado TEXT NOT NULL,
    material_id INTEGER NOT NULL,
    cor TEXT,
    sistema_odontograma TEXT NOT NULL,
    data_criacao TEXT NOT NULL,
    data_aceitacao TEXT,
    data_limite TEXT,
    data_proxima_consulta TEXT,
    data_finalizacao TEXT,
    atualizado_em TEXT NOT NULL,
    FOREIGN KEY (cliente_id) REFERENCES clientes(id),
    FOREIGN KEY (medico_responsavel_id) REFERENCES medicos(id),
    FOREIGN KEY (criado_por_utilizador_id) REFERENCES utilizadores(id),
    FOREIGN KEY (aceite_por_utilizador_id) REFERENCES utilizadores(id),
    FOREIGN KEY (paciente_id) REFERENCES pacientes(id),
    FOREIGN KEY (material_id) REFERENCES materiais(id)
  )
  ''',
  '''
  CREATE TABLE trabalho_dentes (
    trabalho_id INTEGER NOT NULL,
    numero_dente INTEGER NOT NULL,
    atualizado_em TEXT NOT NULL,
    PRIMARY KEY (trabalho_id, numero_dente),
    FOREIGN KEY (trabalho_id) REFERENCES trabalhos(id)
  )
  ''',
  '''
  CREATE TABLE trabalho_material_enviado (
    id_local INTEGER PRIMARY KEY AUTOINCREMENT,
    trabalho_id INTEGER NOT NULL,
    descricao TEXT NOT NULL,
    envio_previsto TEXT NOT NULL,
    atualizado_em TEXT NOT NULL,
    FOREIGN KEY (trabalho_id) REFERENCES trabalhos(id)
  )
  ''',
  '''
  CREATE TABLE etapas (
    id INTEGER PRIMARY KEY,
    trabalho_id INTEGER NOT NULL,
    nome TEXT NOT NULL,
    estado TEXT NOT NULL,
    colaborador_id INTEGER NOT NULL,
    inicio TEXT NOT NULL,
    fim TEXT,
    resultado TEXT,
    encaminhado_para_id INTEGER,
    justificacao_standby TEXT,
    criado_em TEXT NOT NULL,
    atualizado_em TEXT NOT NULL,
    FOREIGN KEY (trabalho_id) REFERENCES trabalhos(id),
    FOREIGN KEY (colaborador_id) REFERENCES utilizadores(id),
    FOREIGN KEY (encaminhado_para_id) REFERENCES utilizadores(id)
  )
  ''',
  '''
  CREATE TABLE notas (
    id INTEGER PRIMARY KEY,
    trabalho_id INTEGER NOT NULL,
    etapa_id INTEGER,
    autor_id INTEGER NOT NULL,
    texto TEXT NOT NULL,
    visibilidade TEXT NOT NULL,
    criado_em TEXT NOT NULL,
    atualizado_em TEXT NOT NULL,
    FOREIGN KEY (trabalho_id) REFERENCES trabalhos(id),
    FOREIGN KEY (etapa_id) REFERENCES etapas(id),
    FOREIGN KEY (autor_id) REFERENCES utilizadores(id)
  )
  ''',
  '''
  CREATE TABLE ficheiros (
    id INTEGER PRIMARY KEY,
    trabalho_id INTEGER NOT NULL,
    nome TEXT NOT NULL,
    tipo TEXT NOT NULL,
    visibilidade TEXT NOT NULL,
    url TEXT NOT NULL,
    criado_em TEXT NOT NULL,
    atualizado_em TEXT NOT NULL,
    FOREIGN KEY (trabalho_id) REFERENCES trabalhos(id)
  )
  ''',
  '''
  CREATE TABLE notificacoes (
    id INTEGER PRIMARY KEY,
    utilizador_id INTEGER NOT NULL,
    trabalho_id INTEGER NOT NULL,
    titulo TEXT NOT NULL,
    mensagem TEXT NOT NULL,
    criado_em TEXT NOT NULL,
    lida INTEGER NOT NULL,
    atualizado_em TEXT NOT NULL,
    FOREIGN KEY (utilizador_id) REFERENCES utilizadores(id),
    FOREIGN KEY (trabalho_id) REFERENCES trabalhos(id)
  )
  ''',
];
