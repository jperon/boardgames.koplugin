# Ludus Latrunculorum

## Definitio

Latrunculorum (vel Ludus Militaris) est lusus antiquus Romanus duorum lusorum, in tabula octo per octo lusus, cum figurinis et strategia capturae. Figurinae lusoris denominantur _latrunculae_ (vel "predones"), significans nexus inter pugnam et strategiam.

## Mensa et Componentes

### Tabula

- **Magnitudo**: VIII × VIII (64 quadrata)
- **Coloratio**: Quadrata alternata (scachista forma), licet pro ludo colores specifici non necessarii sint

### Figurinae

- **Per lusorem**: XX figurinae (denique X ordinibus II figurinarum in qualibet ordinaria)
- **Coloratio**: Duae colorae diversae (albus, niger, vel alia combinatio)
- **Figurinae speciales**: Nulla figurina specialis; omnes figurinae aequales sunt

## Phases Ludi

### Phase Prima: Positio Figurinarum

Lusores vicissim ponunt singulas figurinas suas in tabulam, incipiendo a lusore albo. Figurinae ordinarie in ordinibus primis quattuor ex parte quaque lusoris ponantur. Capturae in hac phase fieri non possunt.

**Sequentia**:

1. Lusor albus unam figurinam ponit
2. Lusor niger unam figurinam ponit
3. Repetendum, donec omnes XX figurinae unius lusoris positae sint

### Phase Secunda: Motiones et Capturae

Postquam omnes figurinae positae sunt, lusores vicissim figurinas suas movent.

## Regulae Motionum

### Motiones Simplices

Figurina potest moveri rectilineariter (horizontal, vertical) ad quadratum vacuum immediatum:

```text
Exemplum motionum simplicium:
  1 2 3 4
1 □ ■ □ □
2 ■ ○ □ □
3 □ □ □ □
4 □ □ □ □

Figurina (○) in 2,2 potest moveri ad:
- (1,2) [supra]
- (3,2) [infra]
- (2,1) [sinister]
- (2,3) [dexter]
```

### Saltationes et Capturae

Figurina potest salire aliam figurinam (proprii lusoris vel capta adversarii) si quadratum post illam figurinam vacuum est:

#### Casus 1: Saltatio Figurinae Proprii Lusoris

- Figurina potest salire propriam figurinam
- Motus non est capturam inducens
- Recursio in plures saltus est possibilis (multi-salti)

#### Casus 2: Saltatio Figurinae Adversarii

- Figurina adversarii salita est **capta**
- Figura capta removetur e tabula
- Recursio in plures saltus cum capturis est possibilis
- Multi-salti cum pluribus capturis unius motus permitti sunt

**Exemplum Salti Simplici**:

```text
  1 2 3 4
1 ○ ■ □ □
2 □ □ □ □
3 □ □ □ □
4 □ □ □ □

Figura (○) in 1,1 salire potest figurinam (■) in 1,2
et atterrare in 1,3 (capturam inducens):

  1 2 3 4
1 □ ✗ ○ □
2 □ □ □ □
3 □ □ □ □
4 □ □ □ □
```

### Regula Multi-Saltus

Postquam figurina figuram adversarii cepit, potest continuare saltus vel moto simplex a novo loco, si plures capturae seu saltationes vacantem locum consequantur:

```text
  1 2 3 4
1 ○ ■ □ ■
2 □ □ □ □
3 □ ■ □ □
4 □ □ □ □

Figura (○) capit:
  1. Figuram in 1,2
  2. Figuram in 1,4
  3. Figuram in 3,2 (per saltationem angulatim permissam)
```

### Restrictiones Motionum

1. **Motus Multiplices Eiusdem Figurinae per Alternas Partes non Licent**: Figurina mota in tunica lusoris non potest de novo moveri antequam alter lusore motus perfecisset. Una sola figura per turnum moveri potest.

2. **Figurinae Captae Immobiles**: Figurina capta non potest amplius moveri neque adhiberi ad alias figurinas capiendas aut saltiendas.

## Regulae Capturae

### Capturam Simplex

Quando duae figurinae lusoris unam adversarii figuram cinxerint (orthogonaliter e duobus lateribus oppositis), figura adversarii capitur:

```text
  1 2 3 4
1 ○ ■ ○ □
2 □ □ □ □

Figura adversarii (■) in 1,2 cincta est figuris (○) in 1,1 et 1,3
→ Capturam inducit
```

### Capturam in Angulis

In angulis tabula, locus duarum adjacentium orthogonalem figurinarum lusoris, orthogonaliter iunctarum, sufficientes sunt ut figuram adversarii capiant:

```text
  1 2 3 4
1 □ ○ □ □
2 ○ ■ □ □
3 □ □ □ □

Figura adversarii (■) in 2,2 est in angulo
Cincta figuris (○) in 1,2 et 2,1
→ Capturam inducit
```

### Figura Saltienda, non Cincta

Quando figurina saliendo aliam figuram transit, capturam inducit per saltationem, non per cinctura:

```text
  1 2 3 4
1 ○ ■ □ □
2 □ □ □ □

Saltatio (○) → ■ → □ operatio:
Figura (■) capitur, licet non cincta sit.
```

### Liberatio e Cinctura per Capturam Alterius

Si una ex figurinis circumdantium lusoris alterius figurinam captam fuerit, figurina cincta est libera:

```text
Antequam:
  ○ ■ ○

Cum una figura (○) capta fuerit:
  ✗ ■ ○

Figura (■) libera manet.
```

### Impedimentum: Capturam non in Motu Recti

Figura mota inter duas figurinas adversarii non capitur, nisi motus sit saltatio:

```text
  1 2 3 4
1 □ ○ □ □
2 ■ × ■ □

Figura (×) in 2,2 movetur (non salit)
inter figuras adversarii (■) in 2,1 et 2,3
→ NON capitur
```

## Progressio Ludi

### Turni Lusorum

1. Lusor albus movet unam figurinam
2. Proximo suo turno, lusor niger movet unam figurinam
3. Post motionem lusoris nigri, lusor albus iterum movet
4. Repetenda donec lusus terminetur

### Remotio Figurinarum Captarum

Antequam lusore suo turno motum perficiat, figuram adversarii captam qui prior captam fuerat remover debet ab tabula:

```text
Sequentia:
1. Lusor A movet figurinam, capiat figuram lusoris B
2. Lusor B incipit suum turnum
3. Lusor B ante suum motum: figuram captam remover
4. Lusor B nunc movet propriam figurinam
```

## Finis Ludi

Lusus terminatur cum unus ex sequentibus eventibus accidit:

### Eventus Finis

1. **Reductio ad Unam Figurinam**: Alter ludentium ad unam tantum figurinam redactus est
   - Alter lusore hac conditione moto, lusus finitur
   - Lusore cum pluribus figurinis vincit

2. **Impossibilitas Motionum**: Alter ludentium nullos motus legitimos perficere potest
   - Lusus finitur
   - Lusore cum pluribus figurinis vincit

3. **Resignatio**: Lusore voluntarie cedit

## Victoria

**Lusore qui plurimas figurinas cepit vincit.**

Numerus figurinarum captarum computatur e tempore initio ludi. Figurinae non captae non recte computantur in victoria.

## Exemplum Motionum Integri Initii

```text
Status Initialis (Finis Positionis):

Lusor Albus (infra):
□ □ □ □ □ □ □ □
□ ○ ○ ○ ○ ○ ○ □
□ ○ ○ ○ ○ ○ ○ □
□ □ □ □ □ □ □ □

(Quattuor spatia in medio)

□ □ □ □ □ □ □ □
□ ■ ■ ■ ■ ■ ■ □
□ ■ ■ ■ ■ ■ ■ □
□ □ □ □ □ □ □ □

Lusor Niger (supra)
```

Post paucos motus:

```text
Figura alba e 2,2 movetur ad 4,2
(motus simplex, vacuum quadratum)

Figura nigra e 6,8 movetur ad 5,7,
saliendo figuram albam e 5,8
(capturam inducens)

...
```

## Notae Implementationis

### Verificationes Motionum

Ante acceptationem motus, verficandum est:

1. Figura mota lusoris currentis est
2. Motus est ad quadratum vacuum (simplex) vel saltiendum
3. Si saltatio: quadratum post figuram transieundum vacuum est
4. Figurina non capta est
5. Multi-salti consenuit cum regula alternas partes

### Computatio Capturae

Post quamque motionem:

1. Verficandum est utrum figurae adversarii cincta sint
2. Verficandum est utrum figurae salientae captae sunt
3. Figurae captae removendae sunt
4. Status-figurae captae annotanda est pro victoria-computatione

### Conditiones Finis

Antequam motus accipiatur:

1. Verficandum est utrum lusore habet motus legitimos
2. Verficandum est utrum numerus figurinarum huius lusoris est 1
3. Si vera est: lusus terminatur, vindex-lusore computatus

## Observationes Historicae

Ludus Latrunculorum est lusus antiquissimus, primum memoratus in scriptis Romanis circa aevum Ciceronis. Structura strategica similis ludis Asiaticis ut Sha (kor Tsyang) est, sed Latrunculorum est proprius quoad regulas capturae.

---

**Notula**: Hoc documentum servit tam pro manual lusorum quam pro guida implementationis programmaticae. Omnes regulae explicite definitae sunt pro claritate computatricis.
