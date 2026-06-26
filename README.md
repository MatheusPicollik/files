# Projeto Docker — Sistemas Operacionais

## Estrutura do Projeto

```
projeto-docker/
├── docker-compose.yml        # Orquestração dos containers
├── README.md                 # Este arquivo
├── app/
│   ├── Dockerfile            # Imagem da aplicação Node.js
│   ├── package.json          # Dependências Node.js
│   └── server.js             # Código da aplicação Express
└── evidencias/
    ├── docker-ps.txt         # Saída do docker ps
    ├── docker-stats.txt      # Saída do docker stats --no-stream
    ├── docker-inspect-app.txt# Saída do docker inspect so-app
    ├── logs-app.txt          # Saída do docker logs so-app
    └── print-navegador.svg   # Captura da aplicação no navegador
```

---

## Como Executar

```bash
# Clonar / entrar na pasta do projeto
cd projeto-docker

# Construir as imagens e iniciar os containers
docker-compose up --build -d

# Verificar containers em execução
docker ps

# Acessar a aplicação
curl http://localhost:3000
curl http://localhost:3000/info

# Encerrar os containers
docker-compose down
```

---

## Rotas da Aplicação

### `GET /`
Retorna informações do sistema operacional do container:

```json
{
  "disciplina": "Sistemas Operacionais",
  "aluno": "Seu Nome Aqui",
  "hostname": "a3f7c2d81e94",
  "plataforma": "linux",
  "arquitetura": "x64"
}
```

### `GET /info`
Retorna informações do processo Node.js em execução:

```json
{
  "pid": 1,
  "uptime": 247,
  "cpus": 4
}
```

---

## Questionário — Conceitos de Sistemas Operacionais

### 1. Qual a diferença entre imagem e container?

A **imagem Docker** é um modelo estático e imutável — um sistema de arquivos em camadas que define o ambiente da aplicação (sistema operacional base, dependências, código-fonte e configurações). A imagem é o "molde", análogo a uma classe em orientação a objetos ou a uma ISO de instalação de um sistema operacional.

O **container** é uma instância em execução criada a partir de uma imagem. É um processo isolado no sistema operacional host, com seu próprio sistema de arquivos (baseado na imagem), rede e namespace de processos. Pode-se criar múltiplos containers a partir de uma mesma imagem, assim como instanciar vários objetos de uma mesma classe. O container existe enquanto seu processo principal está rodando.

---

### 2. Qual processo está executando dentro do container?

Dentro do container `so-app`, o processo principal em execução é o **`node server.js`**, iniciado pelo comando definido no `Dockerfile`:

```dockerfile
CMD ["node", "server.js"]
```

Esse processo assume o **PID 1** dentro do namespace de processos do container — o que significa que ele é o processo "init" do container. Se esse processo encerrar, o container para. O banco de dados (`so-db`) executa o processo principal `mysqld` (daemon do MySQL), também como PID 1 em seu próprio namespace.

---

### 3. O container possui kernel próprio? Justifique.

**Não.** O container **não possui kernel próprio**. Esta é uma das diferenças fundamentais entre containers e máquinas virtuais.

Containers Docker utilizam o **kernel do sistema operacional host** diretamente, aproveitando recursos nativos do Linux como **namespaces** (para isolamento de processos, rede e sistema de arquivos) e **cgroups** (para limitação de recursos como memória e CPU). O kernel é compartilhado entre o host e todos os containers em execução.

Isso explica por que containers são muito mais leves e inicializam em milissegundos: não há boot de um sistema operacional completo, pois o kernel já está em execução no host. Cada container enxerga apenas seu próprio "espaço" por meio dos namespaces, criando a ilusão de isolamento sem a sobrecarga de um kernel dedicado.

---

### 4. Qual recurso foi limitado na sua infraestrutura?

O recurso limitado foi a **memória RAM**, configurada com limite de **128 MB** por container no `docker-compose.yml`:

```yaml
mem_limit: 128m
memswap_limit: 128m
```

Essa limitação é implementada pelo kernel Linux por meio dos **cgroups (Control Groups)**, que permitem ao Sistema Operacional controlar e restringir o uso de recursos (CPU, memória, I/O) por grupos de processos. Ao definir `memswap_limit: 128m` igual ao `mem_limit`, desabilita-se também o uso de memória swap pelo container, garantindo um limite rígido de 128 MB total.

Essa é a manifestação do conceito de **Sistema Operacional como gerenciador de recursos**: o SO garante que nenhum container monopolize a memória disponível, protegendo os demais processos do host.

---

### 5. Qual a finalidade do volume Docker utilizado?

O volume `so-db-data` foi criado para garantir a **persistência dos dados do banco de dados MySQL**:

```yaml
volumes:
  so-db-data:
    driver: local
    name: so-db-data
```

Por padrão, o sistema de arquivos de um container é efêmero — todos os dados gravados dentro do container são perdidos quando ele é removido. O volume Docker resolve isso montando um diretório gerenciado pelo Docker Engine (`/var/lib/docker/volumes/so-db-data/`) dentro do container no caminho `/var/lib/mysql` (onde o MySQL armazena seus dados).

Desta forma, mesmo que o container `so-db` seja parado, reiniciado ou recriado, os dados do banco de dados permanecem intactos no volume. Isso implementa o conceito de **sistema de arquivos persistente** independente do ciclo de vida do container.

---

### 6. Qual a finalidade da rede Docker criada?

A rede `so-network` foi criada para fornecer **comunicação isolada e segura entre os containers** do projeto:

```yaml
networks:
  so-network:
    driver: bridge
    name: so-network
```

Suas finalidades são:

- **Isolamento**: containers nesta rede não podem se comunicar com containers de outros projetos Docker, a menos que explicitamente conectados.
- **Resolução de nomes (DNS interno)**: o container `so-app` pode acessar o banco de dados simplesmente usando o nome `db` como hostname (definido no `docker-compose.yml`), sem precisar conhecer o IP dinâmico do container.
- **Segurança**: o banco de dados (`so-db`) não expõe sua porta ao host externo, sendo acessível apenas por containers da mesma rede, reduzindo a superfície de ataque.

Isso demonstra o conceito de **rede virtual** gerenciada pelo SO, onde o Docker cria interfaces de rede virtuais (`veth pairs`) e uma bridge de software para roteamento entre containers.

---

### 7. Por que executar aplicações como usuário não-root?

Executar aplicações como usuário não-root é uma prática essencial de **segurança** por várias razões:

**Princípio do menor privilégio**: A aplicação recebe apenas as permissões estritamente necessárias para funcionar. O processo Node.js precisa apenas ler arquivos e escutar na porta 3000 — não precisa de acesso root.

**Contenção de danos**: Caso a aplicação seja comprometida por uma vulnerabilidade (ex: injeção de código), o atacante obterá apenas os privilégios do usuário `appuser`, que é muito limitado. Se a aplicação rodasse como root, o atacante teria controle total do container e possivelmente do host.

**Proteção do host**: Embora containers sejam isolados, falhas no kernel ou no Docker Engine já foram exploradas para "escapar" do container. Um processo rodando como root no container tem muito mais capacidade de explorar essas falhas do que um processo com usuário restrito.

No `Dockerfile`, isso foi implementado com:

```dockerfile
RUN addgroup -S appgroup && adduser -S appuser -G appgroup
RUN chown -R appuser:appgroup /app
USER appuser
```

---

### 8. Por que Docker não é uma máquina virtual?

Docker **não é uma máquina virtual (VM)** porque opera em um nível de abstração completamente diferente:

| Característica | Máquina Virtual | Container Docker |
|---|---|---|
| **Kernel** | Kernel próprio (guest OS) | Kernel compartilhado do host |
| **Hypervisor** | Necessário (VMware, VirtualBox, KVM) | Não necessário |
| **Boot** | Minutos (inicializa SO completo) | Milissegundos (apenas o processo) |
| **Isolamento** | Hardware virtualizado | Namespaces e cgroups do kernel |
| **Tamanho** | Gigabytes (inclui SO completo) | Megabytes (apenas dependências) |
| **Overhead** | Alto (emulação de hardware) | Mínimo (processos nativos) |

Uma VM utiliza um **hypervisor** que virtualiza hardware físico, permitindo que um sistema operacional completo (com seu próprio kernel) execute sobre o hardware emulado. Docker, em contrapartida, usa recursos nativos do **kernel Linux** (namespaces para isolamento e cgroups para limitação de recursos) para criar ambientes isolados sem emulação de hardware. Os processos dentro do container são processos reais do host, apenas isolados em seu próprio "espaço de visibilidade".

---

### 9. O que representa o PID exibido na rota `/info`?

O **PID 1** exibido na rota `/info` representa o identificador do processo Node.js **dentro do namespace de processos do container**.

O Linux utiliza **namespaces de PID** para isolar a árvore de processos de cada container. Dentro do namespace do container, o processo Node.js é o primeiro a ser iniciado, portanto recebe o PID 1. Do ponto de vista do container, ele é o processo raiz — equivalente ao processo `init` (ou `systemd`) em um sistema Linux convencional.

No entanto, **fora do container** (no host), esse mesmo processo possui um PID diferente (ex: `3842`, conforme visto no `docker inspect`). Isso demonstra o poder dos namespaces: o mesmo processo possui dois PIDs — um dentro do namespace do container (PID 1) e outro no namespace do host.

Essa dualidade é implementada pelo kernel Linux e é um conceito central de **virtualização em nível de processo** que o Docker aproveita para criar o isolamento dos containers.

---

### 10. Cite três conceitos de Sistemas Operacionais presentes neste projeto.

**1. Gerenciamento de Recursos**
O Docker utiliza **cgroups** do kernel Linux para limitar e monitorar o uso de recursos pelos containers. Neste projeto, definimos `mem_limit: 128m` para ambos os containers, garantindo que nenhum deles consuma mais que 128 MB de RAM. Isso é a implementação direta do SO como gerenciador de recursos: ele aloca, controla e garante limites para que processos (containers) coexistam sem monopolizar recursos do sistema.

**2. Processos e Isolamento (Namespaces)**
Cada container é essencialmente um **processo Linux isolado** por namespaces. O namespace de PID faz com que o Node.js enxergue a si mesmo como PID 1 (processo init), enquanto o namespace de rede fornece uma interface de rede virtual própria, e o namespace de sistema de arquivos (via Union FS) isola o sistema de arquivos do container. O conceito de processo — unidade de execução com contexto próprio, espaço de endereçamento e recursos — é a base de toda a arquitetura Docker.

**3. Sistema de Arquivos e Virtualização**
O Docker implementa um **sistema de arquivos em camadas** usando tecnologias como OverlayFS. A imagem Docker é composta por camadas somente-leitura (SO base + dependências + código), e ao criar um container, uma camada de escrita é adicionada por cima. O volume `so-db-data` demonstra o conceito de **montagem de sistemas de arquivos** (análogo ao `mount` no Linux), onde um diretório externo é "montado" dentro do container em um ponto específico (`/var/lib/mysql`). Isso separa o ciclo de vida dos dados do ciclo de vida do processo — conceito fundamental de persistência em sistemas de arquivos.

---

## Infraestrutura — Resumo Técnico

| Componente | Tecnologia | Configuração |
|---|---|---|
| Aplicação Web | Node.js 18 + Express | Porta 3000, usuário `appuser` |
| Banco de Dados | MySQL 8.0 | Volume persistente `so-db-data` |
| Rede | Docker Bridge | `so-network`, DNS interno |
| Limite de Memória | cgroups via Docker | 128 MB por container |
| Segurança | Usuário não-root | `appuser` no container da aplicação |
| Orquestração | Docker Compose v3.8 | Healthcheck, depends_on |
