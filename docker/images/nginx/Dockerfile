FROM nginx:1.27-alpine

LABEL org.opencontainers.image.title="tp-nginx" \
      org.opencontainers.image.description="Page d'accueil du TP DevOps"

# La page est embarquée dans l'image : le conteneur est autonome.
COPY index.html /usr/share/nginx/html/index.html

EXPOSE 80
