# V138 — mise à jour depuis V137
1. Sauvegarder la base et le dépôt. Exécuter supabase/schema-v138.sql dans SQL Editor.
2. Décompresser ce ZIP et remplacer les fichiers correspondants dans GitHub. Attendre le build Vercel.
3. Salariés > accès intranet : cocher Accès magasinier sur un compte existant. Reconnexion nécessaire. Ce profil donne accès aux demandes et à leur statut, pas aux factures ni au module magasinier admin complet.
4. Gestion > Charges entreprises > Masse salariale : saisir les coûts employeur par mois et salarié. Le théorique utilise les jours lundi–vendredi sans déduction des fériés/congés ; planning utilise les fractions et coûts historiques disponibles. Aucun ajout au résultat de Gestion.
5. Vérifier les graphiques avec une période connue, notamment CA des chantiers archivés, résultat négatif et absence de données. Le graphique résultat représente les dépenses et le résultat positif, pas CA + dépenses.
6. Tester accès salarié standard, magasinier et admin, puis sauvegarde et relecture de deux mois de paie.
Limites : compilation complète non vérifiée faute de dépendances disponibles ; migration non exécutée en production. Le profil magasinier est limité aux demandes, les autres opérations du module restent admin. Les sous-titres génériques et principaux titres ont été retirés, pas tous les textes contextuels.
