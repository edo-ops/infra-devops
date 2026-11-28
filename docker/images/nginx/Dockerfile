FROM nginx:1.27-alpine

LABEL org.opencontainers.image.title="tp-nginx" \
      org.opencontainers.image.description="Page d'accueil du TP DevOps"

# Le dossier app/ contient le site (HTML, CSS, JS) : le conteneur est autonome.
COPY app/ /usr/share/nginx/html/

EXPOSE 80
