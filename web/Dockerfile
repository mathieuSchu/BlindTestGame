FROM node:24-alpine
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --no-audit --no-fund
COPY server.js player.jsx ./
COPY public ./public
RUN npm run build
USER node
EXPOSE 3000
CMD ["node", "server.js"]
