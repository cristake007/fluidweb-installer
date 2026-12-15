# Procesul de documentare

1. Stabilim limitele produsului și catalogul de responsabilități.
2. Discutăm câte o decizie arhitecturală importantă; documentăm alternativele, consecințele și motivele.
3. Fiecare manager primește un contract suficient de precis pentru implementare: scop, non-scop, date deținute, API/SDK, securitate, erori, operațiuni la runtime și criterii verificabile de acceptare.
4. Marcăm explicit stările: DRAFT, ACCEPTED, SUPERSEDED. Numai deciziile confirmate de product owner devin ACCEPTED.
5. Rezolvăm contradicțiile dintre manageri și deciziile critice înainte de implementarea slice-ului afectat.
6. Înainte de a scrie cod pentru noul core, aprobăm specificațiile fundamentale și actualizăm regulile de repository aplicabile noii generații. Documentația veche și `AGENTS.md` descriu încă implementarea Symfony; nu le înlocuim fără o decizie explicită.
7. Testele se derivă din contracte; schimbările arhitecturale ulterioare actualizează documentația înainte de cod.

Documentăm suficient pentru a preveni inconsistențele și deciziile arbitrare ale agenților, fără a pretinde că putem anticipa fiecare detaliu al produsului. Un DRAFT nu este permisiunea de a implementa.
