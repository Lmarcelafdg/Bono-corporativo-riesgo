# Bono-corporativo-riesgo
Estructuración y análisis de riesgo de un programa de bonos corporativos hipotético en RStudio.
# Estructuración y riesgo de un programa de bonos corporativos en RStudio

**Autora:** Luz Marcela Fernández González · Economista

> **Resumen.** Simulé la estructuración de un programa de bonos corporativos de DOP 1,500 millones a 5 años y analicé su riesgo desde dos lados: lo que le cuesta a la empresa y lo que arriesga el inversionista. Con un margen de 1.95% sobre Hacienda, la deuda le cuesta a la empresa 12.5% efectivo anual, pero el bono **no compensa el riesgo de impago**: su ratio de Sharpe (0.32) es menos de la mitad del de un bono de Hacienda al mismo plazo (0.67).

*Caso hipotético con fines de aprendizaje. Ningún número corresponde a una empresa ni a una emisión real.*

---

## Pregunta

¿Cuánto le cuesta de verdad a una empresa emitir este bono, y le conviene a un inversionista comprarlo frente a un bono de Hacienda?

## Supuestos

| Supuesto | Valor |
|---|---|
| Monto del programa | DOP 1,500 millones |
| Plazo | 5 años |
| Pago de intereses | Semestral |
| Tasa de Hacienda a 5 años (referencia) | 10.00% |
| Margen sobre Hacienda (promedio de comparables) | 1.95% |
| Cupón | 11.95% |
| Comisiones iniciales (estructuración, colocación, registro) | 0.75% del monto |
| Probabilidad de impago anual | 2% |
| Pérdida si no paga (LGD) | 60% en promedio |
| Tasa libre de riesgo (para el Sharpe) | 7% |

El margen sale del promedio de cuatro emisiones comparables **hipotéticas** con calificaciones entre A- y A+.

---

## Parte A: la empresa

### Costo real de la deuda

| | Pago al vencimiento (*bullet*) | Amortizable |
|---|---|---|
| Intereses totales | DOP 896 MM | DOP 493 MM |
| Pago más grande | DOP 1,590 MM | DOP 240 MM |
| Costo efectivo anual (TIR) | 12.53% | 12.67% |

El costo efectivo supera el cupón por las comisiones y por la capitalización semestral. La estructura *bullet* es un poco más barata en tasa, pero obliga a la empresa a tener DOP 1,590 MM en un solo día: ese es el **riesgo de refinanciamiento**.

### Capacidad de pago

| Escenario de EBITDA | Cobertura de intereses |
|---|---|
| Bueno | 4.18 veces |
| Normal | 3.07 veces |
| Malo | 1.67 veces |

Por debajo de 2 veces es señal de alerta. Si además solo se coloca el 60% del programa, la empresa recibe DOP 893 MM en vez de DOP 1,489 MM.

---

## Parte B: el inversionista

### Precio y sensibilidad a tasas

Con una **duración modificada de 3.68 años**, si las tasas suben 1 punto el precio cae cerca de 3.7%.

<img width="817" height="540" alt="image" src="https://github.com/user-attachments/assets/3b449646-704a-49a8-9cad-8b419f97c066" />

### Riesgo de tasa: VaR y ES a 1 año

Simulé 10,000 escenarios de cambios de tasa con dos supuestos: distribución normal y colas gruesas (distribución t).

| | VaR | Expected Shortfall |
|---|---|---|
| Normal, 95% | 7.29% | 9.04% |
| Normal, 99% | 10.18% | 11.58% |
| Colas gruesas, 95% | 6.56% | 9.41% |
| Colas gruesas, 99% | 10.98% | **14.78%** |

Al 99%, suponer normalidad subestima la pérdida en los años extremos.

<img width="817" height="540" alt="image" src="https://github.com/user-attachments/assets/70975d53-33e1-443a-9615-6a2da5e74af8" />


### Riesgo de impago

- Probabilidad de impago en 5 años: **9.6%**
- Pérdida esperada: **DOP 5.8 MM por cada DOP 100 MM invertidos**
- ES al 95%: **DOP 71.7 MM**

La pérdida esperada es baja porque el impago es poco probable, pero cuando ocurre la pérdida es grande. Por eso el ES describe mejor este riesgo que el VaR.

<img width="817" height="540" alt="image" src="https://github.com/user-attachments/assets/4450bec6-fbe9-45dc-9dee-db7457dcb43e" />


### ¿Paga bien el riesgo? Ratio de Sharpe

| Bono | Rendimiento esperado | Volatilidad | Sharpe |
|---|---|---|---|
| Corporativo | 10.6% | 11.4% | 0.32 |
| Hacienda | 10.2% | 4.8% | 0.67 |

El corporativo rinde un poco más, pero su riesgo es más del doble. El margen de 1.95% no compensa el riesgo extra.

### Estrés combinado

Tasas +3 puntos, EBITDA en el escenario malo y probabilidad de impago triplicada:

| | Base | Estrés |
|---|---|---|
| Precio del bono | 100.0 | 91.2 |
| Cobertura de intereses | 3.07 veces | 1.67 veces |
| Pérdida esperada (por DOP 100 MM) | DOP 5.8 MM | DOP 16.0 MM |

---

## Conclusiones

1. **El cupón no es el costo real.** Con comisiones y capitalización semestral, la deuda cuesta 12.5% efectivo, no 11.95%.
2. **Pagar todo al final es más barato en tasa, pero más riesgoso.** Concentra DOP 1,590 MM en un solo pago.
3. **La capacidad de pago depende del escenario.** En un año malo, la cobertura cae por debajo del umbral de 2 veces.
4. **Suponer normalidad subestima el riesgo de tasa** en los escenarios extremos.
5. **El impago es poco probable, pero caro.** El ES muestra lo que se pierde cuando sí ocurre.
6. **Con este margen, el bono no compensa su riesgo.** Su Sharpe es la mitad del de Hacienda: un inversionista pediría un margen mayor, o la empresa necesitaría mejor calificación.
7. **Los riesgos llegan juntos.** En estrés, la pérdida esperada casi se triplica.

## Limitaciones

- La probabilidad de impago y la recuperación son supuestos. En República Dominicana no hay estadísticas públicas de impago por calificación, y la escala local no es comparable con la internacional.
- Los resultados dependen de la distribución elegida para simular las tasas.
- El mercado de bonos corporativos dominicano es poco líquido, lo que puede hacer que los precios se vean más estables de lo que son y que el Sharpe se vea mejor de lo que es.
- No incluye impuestos, garantías, redención anticipada ni compromisos contractuales (*covenants*).
- Las comisiones son aproximadas.

## Dónde buscar datos reales

- **Prospectos y registro de emisiones:** Superintendencia del Mercado de Valores (SIMV)
- **Emisiones vigentes y precios:** Bolsa de Valores de la República Dominicana (BVRD)
- **Tasas de política monetaria y de mercado:** Banco Central de la República Dominicana
- **Calificaciones de riesgo:** Pacific Credit Rating y Fitch República Dominicana
- **Probabilidades de impago por calificación:** estudios de S&P y Moody's (escala internacional)

## Cómo reproducirlo

1. Clona o descarga este repositorio.
2. Abre `bono_corporativo_completo.R` en RStudio.
3. Corre el script completo, desde arriba. Solo usa R base, sin paquetes adicionales.
4. Las gráficas se guardan en `graficas/` y las tablas en `resultados/`.

Para cambiar un supuesto, modifica el bloque 1 y vuelve a correr todo.


*Análisis personal y educativo. No es una recomendación de inversión ni representa la posición de ninguna institución.*
