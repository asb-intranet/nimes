# V128 — Gestion des chantiers
Importer app/page.tsx, package.json, package-lock.json et ce guide en conservant les chemins. Aucun SQL supplémentaire, aucune modification Vercel ou webhook.
Cartes compactes, liste mémorisée, recherche, filtres, tri, archives repliables, actions via menu. Les compteurs de prestations utilisent les groupes du planning existant; ils sont masqués si la lecture échoue. Les affectations affichées sont celles du jour ou de la prochaine date de début. L'avancement manuel reste distinct des prestations.
La V128 ne modifie pas le SQL ni le planning V127. Tester le déploiement et les actions sur un chantier fictif.
