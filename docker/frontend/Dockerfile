FROM node:26.15.0-bookworm-slim
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund && chown -R node:node /app
COPY --chown=node:node . .
ENV NG_CLI_ANALYTICS=false
USER node
CMD ["npm", "run", "start", "--", "--host", "0.0.0.0", "--port", "4200"]
