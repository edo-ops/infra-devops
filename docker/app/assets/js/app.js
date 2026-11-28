// Petit script pour montrer que les fichiers JS sont bien servis avec la page.
const loadedAt = document.getElementById('loaded-at');

if (loadedAt) {
  loadedAt.textContent = `Page chargée le ${new Date().toLocaleString('fr-FR')}`;
}
