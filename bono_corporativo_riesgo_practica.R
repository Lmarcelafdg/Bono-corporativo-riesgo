# =============================================================
# Estructuración y riesgo de un programa de bonos corporativos
# Caso HIPOTÉTICO: DOP 1,500 millones, 5 años, cupón semestral
# Autora: Luz Marcela Fernández
# =============================================================
#
# IMPORTANTE: todos los números de este script son SUPUESTOS para
# aprender. No son datos oficiales de ninguna empresa ni emisión.
#
# Parte A: la empresa (estructuración)
#   Bloque 1. Términos del bono y margen por comparables (con gráfico)
#   Bloque 2. Cronograma de pagos: al final vs. amortizable
#   Bloque 3. Costo real para la empresa (TIR con comisiones)
#   Bloque 4. ¿Puede pagar? Cobertura y colocación
#
# Parte B: el inversionista (riesgo)
#   Bloque 5. Precio, rendimiento y duración
#   Bloque 6. Riesgo de tasa: VaR y ES (normal vs. colas gruesas)
#   Bloque 7. Riesgo de impago: pérdida esperada, VaR y ES
#   Bloque 8. Sharpe: ¿el margen paga bien el riesgo?
#   Bloque 9. Estrés combinado: tasas + impago + menos ganancias
#   Bloque 10. Guardar resultados
#
# DÓNDE BUSCAR DATOS REALES (para reemplazar los supuestos):
#   - Prospectos y registro de emisiones: Superintendencia del
#     Mercado de Valores (SIMV), simv.gob.do
#   - Emisiones vigentes, precios y hechos relevantes: Bolsa de
#     Valores de la República Dominicana (BVRD), bvrd.com.do
#   - Tasas de los bonos de Hacienda (curva de referencia): BVRD
#     y la Dirección General de Crédito Público
#   - Tasa de política monetaria y tasas de mercado: Banco
#     Central (BCRD), bancentral.gov.do
#   - Calificaciones de riesgo locales: Pacific Credit Rating
#     (PCR) y Fitch República Dominicana
#   - Probabilidades de impago por calificación: estudios de
#     incumplimiento de S&P y Moody's (escala INTERNACIONAL, no
#     es igual a la escala local dominicana)
# =============================================================

set.seed(123)   # para que las simulaciones den lo mismo cada vez
dir.create("graficas",   showWarnings = FALSE)
dir.create("resultados", showWarnings = FALSE)


# =============================================================
# PARTE A: LA EMPRESA
# =============================================================

# -------------------------------------------------------------
# Bloque 1. Términos del bono
# -------------------------------------------------------------
# Todo el análisis sale de aquí. Si cambias un supuesto, el
# resto del script se actualiza solo.

monto         <- 1500e6   # DOP 1,500 millones
plazo         <- 5        # años
pagos_anio    <- 2        # semestral
tasa_hacienda <- 0.10     # bono de Hacienda a 5 años (referencia)
tasa_libre    <- 0.07     # letras de corto plazo (para el Sharpe)

# El margen (spread) se justifica con emisiones parecidas.
# Estos comparables son HIPOTÉTICOS: empresas inventadas con
# calificaciones parecidas, para aprender. No son datos reales.
comparables <- data.frame(
  emisor        = c("Empresa A", "Empresa B", "Empresa C", "Empresa D"),
  calificacion  = c("A", "A", "A-", "A+"),
  tasa_cupon    = c(0.120, 0.118, 0.125, 0.115),
  tasa_hacienda = c(0.100, 0.099, 0.101, 0.100)
)
comparables$spread <- comparables$tasa_cupon - comparables$tasa_hacienda
print(comparables)

spread <- mean(comparables$spread)        # margen promedio del mercado
cupon  <- tasa_hacienda + spread           # cupón = referencia + riesgo
cat("\nMargen promedio:", round(spread * 100, 2), "% | Cupón:", round(cupon * 100, 2), "%\n")

# Gráfico: margen de cada comparable y el promedio que usamos
graficar_comparables <- function() {
  orden <- order(comparables$spread)
  barplot(comparables$spread[orden] * 100,
          names.arg = paste0(comparables$emisor[orden], "\n(", comparables$calificacion[orden], ")"),
          col = "steelblue", border = NA, ylim = c(0, max(comparables$spread) * 100 * 1.25),
          ylab = "Margen sobre Hacienda (%)",
          main = "Margen de emisiones comparables (hipotéticas)")
  abline(h = spread * 100, col = "red", lty = 2, lwd = 2)
  legend("topleft", paste0("Promedio usado: ", round(spread * 100, 2), "%"),
         col = "red", lty = 2, lwd = 2, bty = "n")
}
graficar_comparables()


# -------------------------------------------------------------
# Bloque 2. Cronograma de pagos
# -------------------------------------------------------------
# "bullet": paga solo intereses y devuelve todo el capital al final
# "amortizable": devuelve el capital en partes iguales cada semestre

cronograma <- function(monto, cupon, plazo, pagos_anio, tipo = "bullet") {
  n <- plazo * pagos_anio
  if (tipo == "bullet") {
    principal <- c(rep(0, n - 1), monto)
  } else {
    principal <- rep(monto / n, n)
  }
  saldo_inicio <- monto - c(0, cumsum(principal)[-n])
  interes      <- saldo_inicio * cupon / pagos_anio
  data.frame(periodo = 1:n, anio = (1:n) / pagos_anio,
             saldo_inicio, interes, principal, pago = interes + principal)
}

crono_bullet <- cronograma(monto, cupon, plazo, pagos_anio, "bullet")
crono_amort  <- cronograma(monto, cupon, plazo, pagos_anio, "amortizable")

cat("\nIntereses totales (DOP MM)  bullet:", round(sum(crono_bullet$interes) / 1e6, 1),
    "| amortizable:", round(sum(crono_amort$interes) / 1e6, 1), "\n")
cat("Pago más grande (DOP MM)    bullet:", round(max(crono_bullet$pago) / 1e6, 1),
    "| amortizable:", round(max(crono_amort$pago) / 1e6, 1), "\n")
# El bullet paga más intereses, pero el amortizable reparte la
# carga. El bullet obliga a tener DOP 1,500MM el último día:
# eso es el RIESGO DE REFINANCIAMIENTO.


# -------------------------------------------------------------
# Bloque 3. Costo real para la empresa (TIR)
# -------------------------------------------------------------
# La empresa no recibe los 1,500MM completos: paga comisiones de
# estructuración, colocación y registro al inicio (supuestos).

comision_inicial <- 0.0075   # 0.75% del monto, todo junto (supuesto)

tir_empresa <- function(crono, monto, comision, pagos_anio) {
  flujos <- c(monto * (1 - comision), -crono$pago)   # recibe hoy, paga después
  van    <- function(r) sum(flujos / (1 + r)^(0:(length(flujos) - 1)))
  r_periodo <- uniroot(van, c(1e-6, 1))$root         # tasa por semestre
  (1 + r_periodo)^pagos_anio - 1                     # tasa efectiva anual
}

costo_bullet <- tir_empresa(crono_bullet, monto, comision_inicial, pagos_anio)
costo_amort  <- tir_empresa(crono_amort,  monto, comision_inicial, pagos_anio)
cat("\nCosto efectivo anual  bullet:", round(costo_bullet * 100, 2),
    "% | amortizable:", round(costo_amort * 100, 2), "%\n")
# Sale más alto que el cupón por dos razones: las comisiones y
# que la tasa semestral se compone (12% nominal da más de 12% efectivo).
# El amortizable sale un poco más caro en tasa porque las mismas
# comisiones se reparten en menos tiempo promedio de deuda.


# -------------------------------------------------------------
# Bloque 4. ¿Puede pagar?
# -------------------------------------------------------------
# 4a. Cobertura de intereses = ganancias operativas (EBITDA) / intereses
# Menos de 2 veces es señal de alerta. EBITDA HIPOTÉTICO.

ebitda <- c(bueno = 750e6, normal = 550e6, malo = 300e6)
intereses_anio1 <- sum(crono_bullet$interes[crono_bullet$anio <= 1])
cobertura <- ebitda / intereses_anio1
print(round(cobertura, 2))

# 4b. Colocación: ¿y si los inversionistas no compran todo?
colocado <- c(total = 1.00, parcial = 0.80, baja = 0.60)
recibido_neto <- monto * colocado * (1 - comision_inicial)
print(round(recibido_neto / 1e6, 1))


# =============================================================
# PARTE B: EL INVERSIONISTA
# =============================================================

# -------------------------------------------------------------
# Bloque 5. Precio, rendimiento y duración
# -------------------------------------------------------------
# Precio por cada 100 de valor facial (bono bullet).

precio_bono <- function(rend, cupon, plazo, pagos_anio, facial = 100) {
  n <- plazo * pagos_anio
  c <- facial * cupon / pagos_anio
  t <- 1:n
  sum(c / (1 + rend / pagos_anio)^t) + facial / (1 + rend / pagos_anio)^n
}

duracion_mod <- function(rend, cupon, plazo, pagos_anio, facial = 100) {
  n  <- plazo * pagos_anio
  t  <- 1:n
  fl <- rep(facial * cupon / pagos_anio, n); fl[n] <- fl[n] + facial
  vp <- fl / (1 + rend / pagos_anio)^t
  macaulay <- sum((t / pagos_anio) * vp) / sum(vp)   # en años
  macaulay / (1 + rend / pagos_anio)
}

precio_hoy <- precio_bono(cupon, cupon, plazo, pagos_anio)   # a la par = 100
dur        <- duracion_mod(cupon, cupon, plazo, pagos_anio)
cat("\nPrecio hoy:", round(precio_hoy, 2), "| Duración modificada:", round(dur, 2), "años\n")
# Duración 3.7 quiere decir: si la tasa sube 1%, el precio baja ~3.7%.

rendimientos <- seq(0.06, 0.20, by = 0.005)
precios <- sapply(rendimientos, precio_bono, cupon = cupon, plazo = plazo, pagos_anio = pagos_anio)

graficar_precio <- function() {
  plot(rendimientos * 100, precios, type = "l", lwd = 2,
       xlab = "Rendimiento exigido por el mercado (%)", ylab = "Precio (por 100)",
       main = "Si las tasas suben, el precio del bono baja")
  abline(h = 100, v = cupon * 100, lty = 3)
}
graficar_precio()


# -------------------------------------------------------------
# Bloque 6. Riesgo de tasa: VaR y ES
# -------------------------------------------------------------
# Pregunta: en 1 año, ¿cuánto puede bajar el VALOR DE MERCADO del
# bono si las tasas cambian? Esto le importa a quien valora a
# mercado (una AFP, un fondo). Simulamos 10,000 escenarios con dos
# supuestos: campana normal y colas gruesas (distribución t).

n_sim     <- 10000
vol_tasas <- 0.015   # las tasas suelen moverse ~1.5 puntos al año (supuesto)
gl        <- 4       # grados de libertad de la t: menos = colas más gruesas

cambio_normal <- rnorm(n_sim, 0, vol_tasas)
cambio_colas  <- vol_tasas * rt(n_sim, df = gl) / sqrt(gl / (gl - 2))

precio_1anio <- function(cambio) {
  sapply(cupon + cambio, precio_bono, cupon = cupon,
         plazo = plazo - 1, pagos_anio = pagos_anio)
}
p1_normal <- precio_1anio(cambio_normal)
p1_colas  <- precio_1anio(cambio_colas)

# Cambio en el precio (sin cupones): lo que mide el VaR de mercado
r_normal <- p1_normal / precio_hoy - 1
r_colas  <- p1_colas  / precio_hoy - 1
# Rendimiento total (precio + cupones cobrados): lo usa el Sharpe
r_total_colas <- (p1_colas + 100 * cupon) / precio_hoy - 1

var_es <- function(r, p = 0.05) {
  frontera <- quantile(r, p)
  c(VaR = -as.numeric(frontera), ES = -mean(r[r <= frontera]))
}
riesgo_tasa <- rbind(
  normal_95 = var_es(r_normal, 0.05), normal_99 = var_es(r_normal, 0.01),
  colas_95  = var_es(r_colas,  0.05), colas_99  = var_es(r_colas,  0.01)
)
print(round(riesgo_tasa * 100, 2))
# En % del valor, y en positivo = pérdida. Fíjate que con colas
# gruesas el 99% sale peor: la normal subestima los años extremos.

graficar_riesgo_tasa <- function() {
  hist(r_colas * 100, breaks = 200, col = "grey85", border = "white",
       xlim = quantile(r_colas * 100, c(0.002, 0.998)),
       main = "Cambio en el precio del bono a 1 año",
       xlab = "Cambio en el precio (%)", freq = FALSE)
  lines(density(r_normal * 100), lwd = 2, col = "blue")
  abline(v = -riesgo_tasa["colas_95", "VaR"] * 100, col = "red", lty = 2, lwd = 2)
  legend("topleft", c("Colas gruesas (barras)", "Normal (línea)", "VaR 95%"),
         col = c("grey60", "blue", "red"), lwd = c(8, 2, 2), lty = c(1, 1, 2), bty = "n")
}
graficar_riesgo_tasa()


# -------------------------------------------------------------
# Bloque 7. Riesgo de impago
# -------------------------------------------------------------
# Pérdida esperada = probabilidad de impago x lo que se pierde x monto
# PD y LGD son SUPUESTOS (no hay estadística pública local).

pd_anual   <- 0.02   # 2% de probabilidad de impago cada año
lgd        <- 0.60   # si no paga, se pierde el 60% (se recupera 40%)
inversion  <- 100e6  # posición de un inversionista: DOP 100 millones

pd_acumulada <- 1 - (1 - pd_anual)^plazo
perdida_esperada <- pd_acumulada * lgd * inversion
cat("\nProbabilidad de impago en 5 años:", round(pd_acumulada * 100, 2), "%\n")
cat("Pérdida esperada aprox. (DOP MM):", round(perdida_esperada / 1e6, 2), "\n")

# Simulación: en cada escenario, ¿la empresa deja de pagar en
# algún momento de los 5 años? Y si deja, ¿cuánto se pierde?
# Lo que se recupera tampoco se sabe con certeza: lo simulamos
# alrededor de 60% de pérdida (distribución beta, promedio 0.60).
impago_5anios <- runif(n_sim) < pd_acumulada
lgd_sim <- rbeta(n_sim, 6, 4)
perdida <- ifelse(impago_5anios, lgd_sim * inversion, 0)

riesgo_impago <- c(
  prob_simulada = mean(impago_5anios),
  perdida_media = mean(perdida),
  VaR_95 = as.numeric(quantile(perdida, 0.95)),
  ES_95  = mean(perdida[perdida >= quantile(perdida, 0.95)]),
  VaR_99 = as.numeric(quantile(perdida, 0.99)),
  ES_99  = mean(perdida[perdida >= quantile(perdida, 0.99)])
)
print(round(riesgo_impago[-1] / 1e6, 2))
# Ojo: el impago es "todo o nada". Aquí pasa en ~10% de los
# escenarios, así que el VaR 95% ya cae dentro de los impagos.
# Si la probabilidad fuera menor que 5%, el VaR 95% saldría 0
# aunque el riesgo exista. Por eso el ES es mejor medida aquí:
# mira lo que pasa cuando el impago sí ocurre.

graficar_impago <- function() {
  hist(perdida[perdida > 0] / 1e6, breaks = 30, col = "salmon", border = "white",
       main = paste0("Pérdida cuando la empresa no paga (",
                     round(mean(perdida > 0) * 100, 1), "% de los escenarios)"),
       xlab = "Pérdida (DOP millones)")
}
graficar_impago()


# -------------------------------------------------------------
# Bloque 8. Sharpe
# -------------------------------------------------------------
# Rendimiento a 1 año combinando tasa + impago, comparado contra
# un bono de Hacienda con el mismo plazo (solo riesgo de tasa).
# Sharpe = (rendimiento esperado - tasa libre) / volatilidad

impago_anio1 <- runif(n_sim) < pd_anual
r_corp <- ifelse(impago_anio1, (1 - lgd) - 1, r_total_colas)

precio_hac_hoy <- precio_bono(tasa_hacienda, tasa_hacienda, plazo, pagos_anio)
p1_hac <- sapply(tasa_hacienda + cambio_colas, precio_bono, cupon = tasa_hacienda,
                 plazo = plazo - 1, pagos_anio = pagos_anio)
r_hac <- (p1_hac + 100 * tasa_hacienda) / precio_hac_hoy - 1

sharpe <- function(r) (mean(r) - tasa_libre) / sd(r)
tabla_sharpe <- data.frame(
  bono = c("Corporativo", "Hacienda"),
  rend_esperado = c(mean(r_corp), mean(r_hac)),
  volatilidad   = c(sd(r_corp), sd(r_hac)),
  sharpe        = c(sharpe(r_corp), sharpe(r_hac))
)
print(tabla_sharpe, digits = 3)
# Pregunta clave: ¿el margen extra del corporativo compensa el
# riesgo de impago? Si su Sharpe es menor que el de Hacienda, no.


# -------------------------------------------------------------
# Bloque 9. Estrés combinado
# -------------------------------------------------------------
# En la vida real los problemas llegan juntos: suben las tasas,
# a la empresa le va peor y aumenta la probabilidad de impago.

estres <- data.frame(
  escenario   = c("Base", "Estrés"),
  cambio_tasa = c(0, 0.03),     # +3 puntos
  pd_anual    = c(pd_anual, pd_anual * 3),
  ebitda      = unname(c(ebitda["normal"], ebitda["malo"]))
)
estres$precio_bono <- sapply(cupon + estres$cambio_tasa, precio_bono,
                             cupon = cupon, plazo = plazo - 1, pagos_anio = pagos_anio)
estres$cobertura <- estres$ebitda / intereses_anio1
estres$perdida_esperada_MM <- (1 - (1 - estres$pd_anual)^plazo) * lgd * inversion / 1e6
print(estres, digits = 3)


# -------------------------------------------------------------
# Bloque 10. Guardar resultados
# -------------------------------------------------------------
resumen <- data.frame(
  medida = c("Cupón", "Costo efectivo bullet", "Costo efectivo amortizable",
             "Duración modificada", "VaR 95% tasa (colas)", "ES 95% tasa (colas)",
             "Prob. impago 5 años", "Pérdida esperada (DOP MM, por 100MM)",
             "Sharpe corporativo", "Sharpe Hacienda"),
  valor = c(cupon, costo_bullet, costo_amort, dur,
            riesgo_tasa["colas_95", "VaR"], riesgo_tasa["colas_95", "ES"],
            pd_acumulada, perdida_esperada / 1e6,
            tabla_sharpe$sharpe[1], tabla_sharpe$sharpe[2])
)
write.csv(resumen, "resultados/tabla_resumen.csv", row.names = FALSE)
write.csv(crono_bullet, "resultados/cronograma_bullet.csv", row.names = FALSE)
write.csv(crono_amort,  "resultados/cronograma_amortizable.csv", row.names = FALSE)

png("graficas/comparables.png", 900, 550);     graficar_comparables(); invisible(dev.off())
png("graficas/precio_vs_tasa.png", 900, 550);  graficar_precio();      invisible(dev.off())
png("graficas/riesgo_tasa.png", 900, 550);     graficar_riesgo_tasa(); invisible(dev.off())
png("graficas/perdida_impago.png", 900, 550);  graficar_impago();      invisible(dev.off())

cat("\nListo. Resultados en resultados/ y gráficas en graficas/\n")
