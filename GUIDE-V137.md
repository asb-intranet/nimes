# V137 — mise à jour depuis V136
Décompresser le ZIP de mise à jour et remplacer les fichiers aux mêmes chemins dans GitHub, branche main. Aucun SQL ni variable Vercel supplémentaire. Attendre le build Ready avant de tester.

- Salarié : onglets Planning, Prestations, Matériel, Messages ; semaine commune ; suppression du titre d’intervention sous le chantier ; prestations et matériel associé dans l’onglet dédié.
- Admin : consignes vides masquées sauf lors de l’édition de l’intervention ou de l’équipe ; ajout de prestation en haut de liste ; cartes compactes.
- Paramètres : codes supplémentaires activables, modifiables et désactivables par rubrique, conservés dans le navigateur comme en V136. Ce ne sont pas des autorisations serveur. Les codes existants sont conservés. Ne pas considérer cette fonction comme une protection des données.
- Vérifier sur PC et téléphone : semaine, validation/dévalidation, demandes et messages, édition des prestations, affectations, consignes, codes. Aucun changement de base de données.
- Contrôle syntaxique TypeScript effectué ; compilation complète non validée (dépendances indisponibles dans l’environnement).
