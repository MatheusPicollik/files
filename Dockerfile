# Imagem base oficial do Node.js (versão LTS Alpine para menor tamanho)
FROM node:18-alpine

# Metadados da imagem
LABEL maintainer="Aluno SO"
LABEL description="Aplicação Node.js - Projeto Sistemas Operacionais"

# Definir diretório de trabalho dentro do container
WORKDIR /app

# Copiar arquivos de dependências primeiro (aproveita cache do Docker)
COPY package.json ./

# Instalar dependências da aplicação
RUN npm install --omit=dev

# Copiar o restante do código-fonte
COPY server.js ./

# Criar usuário não-root para executar a aplicação
# Boa prática de segurança: nunca rodar como root em produção
RUN addgroup -S appgroup && adduser -S appuser -G appgroup

# Ajustar permissões do diretório para o novo usuário
RUN chown -R appuser:appgroup /app

# Trocar para o usuário não-root
USER appuser

# Expor a porta que a aplicação usa
EXPOSE 3000

# Comando para iniciar a aplicação
CMD ["node", "server.js"]
