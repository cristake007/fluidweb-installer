# Procesul de documentare

1. Core boundary, stack, catalog manageri și engines sunt referința activă.
2. Grill Me: o decizie importantă pe rând. Alternative, motive, consecințe, riscuri și dovezi. Doar product owner aprobă; DRAFT, ACCEPTED, SUPERSEDED.
3. Separă cerințele de dovada fezabilității. PoC izolat înainte de cod dependent; versiuni, comenzi, rezultate și limite.
4. Contracte: scop, non-scop, proprietatea datelor, API/SDK, securitate, erori, lifecycle, criterii verificabile.
5. O singură documentație activă; legacy și Git sunt istorice. Detaliile istorice Spring Boot/PF4J/JPA sau PHP necesită revizie pentru Java/Open Liberty/Felix, nu aprobare implicită.
6. Implementare incrementală cu Task Contract, teste și review independent. Păstrează harness și protecțiile.
7. Actualizează documentația și evidența capabilităților odată cu verificarea. Comentarii concise în engleză pentru fiecare fișier sursă/test scris manual, Javadoc/TSDoc public, explicații ale invariantelor. Nu comenta evidentul și nu strica JSON.

Echivalentul Java independent al Morph Data are propriul proces Grill Me → PRD aprobat → implementare; nu anticipa API-ul în FluidWeb.
