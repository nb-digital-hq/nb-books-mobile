//! Lo que Dart puede pedir al motor. Cada función es síncrona en Rust y
//! `flutter_rust_bridge` la lleva a un hilo de trabajo: abrir o pintar un
//! capítulo no bloquea la interfaz.

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex, OnceLock, PoisonError};

use nb_books_lector::error::NbError;
use nb_books_lector::mundo::{self, Ajuste, Ajustes, NameChange, Recorrido};
use nb_books_lector::reader::comic::ComicFactory;
use nb_books_lector::reader::epub::{EpubDocument, EpubFactory};
use nb_books_lector::reader::pdf::{PdfDocument, PdfFactory};
use nb_books_lector::reader::{DocumentProvider, Locator, NativePosition, ProviderRegistry};
use nb_books_lector::repaso_espaciado::{
    reproducir, CalificacionRepaso, EstadoRepaso, Programacion,
};
use nb_books_lector::retos::{self, Definicion, Pasaje};
use serde::{Deserialize, Serialize};

/// Un fallo del motor, con el mismo código estable que usa NB Books. Dart lo
/// traduce; nunca enseña un mensaje interno.
#[derive(Debug)]
pub struct FalloDelMotor {
    pub codigo: String,
}

impl From<NbError> for FalloDelMotor {
    fn from(e: NbError) -> Self {
        Self {
            codigo: e.code().to_owned(),
        }
    }
}

fn invalido() -> FalloDelMotor {
    FalloDelMotor {
        codigo: "INTERNAL".to_owned(),
    }
}

type Resultado<T> = Result<T, FalloDelMotor>;

struct Motor {
    registro: ProviderRegistry,
    recursos_epub: PathBuf,
    abiertos: Mutex<HashMap<u64, Arc<dyn DocumentProvider>>>,
    /// Los nombres de cada documento abierto, desde la primera vez que se piden.
    recorridos: Mutex<HashMap<u64, Arc<Recorrido>>>,
    siguiente: AtomicU64,
}

static MOTOR: OnceLock<Motor> = OnceLock::new();

fn motor() -> Resultado<&'static Motor> {
    MOTOR.get().ok_or_else(|| FalloDelMotor {
        codigo: "COMPONENT_UNAVAILABLE".to_owned(),
    })
}

fn documento(id: u64) -> Resultado<Arc<dyn DocumentProvider>> {
    motor()?
        .abiertos
        .lock()
        .unwrap_or_else(PoisonError::into_inner)
        .get(&id)
        .cloned()
        .ok_or_else(|| FalloDelMotor {
            codigo: "DOCUMENT_NOT_FOUND".to_owned(),
        })
}

fn json<T: Serialize>(valor: &T) -> Resultado<String> {
    serde_json::to_string(valor).map_err(|_| invalido())
}

fn leer<T: for<'a> Deserialize<'a>>(texto: &str) -> Resultado<T> {
    serde_json::from_str(texto).map_err(|_| invalido())
}

/// Prepara el motor con la carpeta donde guardar lo que pinta (páginas de PDF y
/// de cómic) y los recursos de los EPUB. Llamarlo dos veces no hace nada.
#[flutter_rust_bridge::frb(sync)]
pub fn preparar(cache: String) {
    let raiz = PathBuf::from(cache);
    MOTOR.get_or_init(|| {
        let mut registro = ProviderRegistry::new();
        registro.register(Box::new(EpubFactory::new(raiz.join("epub"))));
        registro.register(Box::new(ComicFactory::new(raiz.join("comic"))));
        registro.register(Box::new(PdfFactory::new(raiz.join("pdf"))));
        Motor {
            registro,
            recursos_epub: raiz.join("epub"),
            abiertos: Mutex::new(HashMap::new()),
            recorridos: Mutex::new(HashMap::new()),
            siguiente: AtomicU64::new(1),
        }
    });
}

/// Los tipos de documento que esta instalación sabe abrir.
#[flutter_rust_bridge::frb(sync)]
pub fn tipos_admitidos() -> Vec<String> {
    MOTOR.get().map_or_else(Vec::new, |m| {
        m.registro
            .media_types()
            .into_iter()
            .map(str::to_owned)
            .collect()
    })
}

/// Lo que se sabe de un documento al abrirlo, de una vez: capacidades e índice.
#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct Apertura {
    id: u64,
    media_type: String,
    capabilities: nb_books_lector::reader::ReaderCapabilities,
    navigation: nb_books_lector::reader::Navigation,
    spine: Option<Vec<String>>,
}

/// Abre un documento y devuelve su apertura en JSON. El identificador vale
/// hasta [`cerrar`].
pub fn abrir(ruta: String, tipo: String) -> Resultado<String> {
    let m = motor()?;
    let (doc, spine): (Arc<dyn DocumentProvider>, Option<Vec<String>>) =
        if tipo == "application/epub+zip" {
            let epub =
                EpubDocument::open_con_recursos(Path::new(&ruta), Some(m.recursos_epub.clone()))?;
            let spine = epub.spine().into_iter().map(str::to_owned).collect();
            (Arc::new(epub), Some(spine))
        } else {
            (Arc::from(m.registro.open(&tipo, Path::new(&ruta))?), None)
        };
    let id = m.siguiente.fetch_add(1, Ordering::Relaxed);
    let apertura = Apertura {
        id,
        media_type: doc.media_type().to_owned(),
        capabilities: doc.capabilities(),
        navigation: doc.navigation()?,
        spine,
    };
    m.abiertos
        .lock()
        .unwrap_or_else(PoisonError::into_inner)
        .insert(id, doc);
    json(&apertura)
}

/// Suelta un documento abierto. Cerrar lo que no está abierto no es un error.
#[flutter_rust_bridge::frb(sync)]
pub fn cerrar(id: u64) {
    if let Some(m) = MOTOR.get() {
        m.abiertos
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .remove(&id);
        m.recorridos
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .remove(&id);
    }
}

/// Pinta una posición: el marcado saneado de un capítulo o la imagen de una
/// página. `posicion` es un `NativePosition` en JSON.
pub fn pintar(id: u64, posicion: String) -> Resultado<String> {
    let doc = documento(id)?;
    json(&doc.render(&leer::<NativePosition>(&posicion)?)?)
}

/// Dónde cae un Locator en este documento, y con qué precisión.
pub fn resolver(id: u64, locator: String) -> Resultado<String> {
    let doc = documento(id)?;
    json(&doc.resolve(&leer::<Locator>(&locator)?)?)
}

/// El Locator de una posición nativa.
pub fn locator_en(id: u64, posicion: String) -> Resultado<String> {
    let doc = documento(id)?;
    json(&doc.locator_at(&leer::<NativePosition>(&posicion)?)?)
}

/// El Locator de una cita: es como se ancla una selección y como se apunta
/// dónde se quedó la lectura, igual que en el PC.
///
/// `antes` es lo que va justo delante de una selección, para que una palabra que se
/// repite en la página se ancle donde se seleccionó.
pub fn locator_de_cita(
    id: u64,
    cita: String,
    pista: Option<f64>,
    antes: Option<String>,
) -> Resultado<String> {
    let doc = documento(id)?;
    json(&doc.locator_for_selection(&cita, pista, antes.as_deref().unwrap_or_default())?)
}

/// El texto a partir de un Locator, para la voz y para citar.
pub fn texto_desde(id: u64, locator: String, largo: u32) -> Resultado<String> {
    let doc = documento(id)?;
    Ok(doc.text_range(&leer::<Locator>(&locator)?, largo as usize)?)
}

/// La capa de texto de una página que se pinta como imagen.
pub fn capa_de_texto(id: u64, posicion: String) -> Resultado<String> {
    let doc = documento(id)?;
    json(&doc.text_layer(&leer::<NativePosition>(&posicion)?)?)
}

/// El tamaño intrínseco de una página que se pinta como imagen.
pub fn tamano_de_pagina(id: u64, posicion: String) -> Resultado<String> {
    let doc = documento(id)?;
    json(&doc.page_size(&leer::<NativePosition>(&posicion)?)?)
}

/// Los fragmentos de texto del documento, con su Locator: es lo que busca el
/// teléfono dentro de un libro sin el índice del PC.
pub fn fragmentos(id: u64, maximo: u32) -> Resultado<String> {
    let doc = documento(id)?;
    json(&doc.text_chunks(maximo as usize)?)
}

#[derive(Serialize)]
struct Metadatos {
    titulo: Option<String>,
    autores: Vec<String>,
    idioma: Option<String>,
    editorial: Option<String>,
    fecha: Option<String>,
    serie: Option<String>,
    sinopsis: Option<String>,
}

/// Lo que un libro dice de sí mismo, para darlo de alta en el teléfono con su
/// título y su autoría y no con el nombre del archivo.
pub fn metadatos(ruta: String, tipo: String) -> Resultado<String> {
    let ruta = Path::new(&ruta);
    let m = match tipo.as_str() {
        "application/epub+zip" => nb_books_lector::epub::read_metadata(ruta)?,
        nb_books_lector::reader::comic::MEDIA_TYPE => {
            nb_books_lector::reader::comic::read_metadata(ruta)?
        }
        nb_books_lector::reader::pdf::MEDIA_TYPE => {
            PdfDocument::open(ruta, &motor()?.recursos_epub.with_file_name("pdf"))?
                .declared_metadata()
        }
        _ => {
            return json(&Metadatos {
                titulo: None,
                autores: Vec::new(),
                idioma: None,
                editorial: None,
                fecha: None,
                serie: None,
                sinopsis: None,
            })
        }
    };
    json(&Metadatos {
        titulo: m.title,
        autores: m
            .creators
            .into_iter()
            .filter(|c| matches!(c.role, nb_books_lector::epub::Papel::Autor))
            .map(|c| c.name)
            .collect(),
        idioma: m.language,
        editorial: m.publisher,
        fecha: m.date,
        serie: m.series,
        sinopsis: m.description,
    })
}

/// Los capítulos de un EPUB en orden de lectura. Pasar de capítulo sigue el
/// lomo y no el índice: hay libros cuyo índice se salta capítulos enteros.
pub fn lomo(ruta: String) -> Resultado<Vec<String>> {
    let doc = nb_books_lector::reader::epub::EpubDocument::open(Path::new(&ruta))?;
    Ok(doc.spine().into_iter().map(str::to_owned).collect())
}

/// La huella de un archivo, con el mismo formato que la del PC: es lo que dice
/// que un libro del teléfono y uno del PC son el mismo.
pub fn huella(ruta: String) -> Resultado<String> {
    let (hash, _) = nb_books_lector::library::hash_file(Path::new(&ruta))?;
    Ok(hash.as_str().to_owned())
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct EntradaRepaso {
    repeticiones: u32,
    intervalo_dias: u32,
    facilidad: f64,
    vence_en: String,
    repasada_en: Option<String>,
    /// `[instante, calificación]`, ya en orden.
    repasos: Vec<(String, String)>,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct SalidaRepaso {
    repeticiones: u32,
    intervalo_dias: u32,
    facilidad: f64,
    vence_en: String,
    repasada_en: Option<String>,
}

/// Reproduce los repasos de una tarjeta sobre su base con SM-2: el mismo
/// cálculo, en el mismo orden, que hace el PC, así que los dos llegan al mismo
/// resultado sin elegir a nadie (ADR-002).
pub fn reproducir_repasos(entrada: String) -> Resultado<String> {
    let e: EntradaRepaso = leer(&entrada)?;
    let repasos = e
        .repasos
        .into_iter()
        .map(|(cuando, cal)| Ok((cuando, CalificacionRepaso::desde_str(&cal)?)))
        .collect::<Result<Vec<_>, NbError>>()?;
    let p = reproducir(
        Programacion {
            estado: EstadoRepaso {
                repetitions: e.repeticiones,
                interval_days: e.intervalo_dias,
                ease_factor: e.facilidad,
            },
            due_at: e.vence_en,
            last_reviewed_at: e.repasada_en,
        },
        &repasos,
    )?;
    json(&SalidaRepaso {
        repeticiones: p.estado.repetitions,
        intervalo_dias: p.estado.interval_days,
        facilidad: p.estado.ease_factor,
        vence_en: p.due_at,
        repasada_en: p.last_reviewed_at,
    })
}

/// Una corrección de «Quién es quién», como viaja en el manifiesto del PC.
#[derive(Serialize, Deserialize)]
struct NombreCorregido {
    clave: String,
    une_a: Option<String>,
}

fn ajustes(texto: &str) -> Resultado<Ajustes> {
    Ok(leer::<Vec<NombreCorregido>>(texto)?
        .into_iter()
        .map(|n| (n.clave, n.une_a.map_or(Ajuste::Ocultar, Ajuste::Unir)))
        .collect())
}

fn recorrido(id: u64, doc: &dyn DocumentProvider) -> Resultado<Arc<Recorrido>> {
    let hechos = &motor()?.recorridos;
    if let Some(r) = hechos
        .lock()
        .unwrap_or_else(PoisonError::into_inner)
        .get(&id)
    {
        return Ok(Arc::clone(r));
    }
    let nuevo = Arc::new(Recorrido::de(doc)?);
    // Si se cerró mientras se recorría, no se guarda: nadie lo quitaría.
    if documento(id).is_ok() {
        hechos
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .insert(id, Arc::clone(&nuevo));
    }
    Ok(nuevo)
}

/// Quién sale en el libro, por dónde y con quién: hasta `hasta` (de 0 a 1), o en
/// todo él si es nulo. `corregido` es la lista de correcciones de la edición.
pub fn quien_es_quien(id: u64, hasta: Option<f64>, corregido: String) -> Resultado<String> {
    let doc = documento(id)?;
    json(&recorrido(id, &*doc)?.mundo(hasta, &ajustes(&corregido)?))
}

/// Los pasajes donde sale un nombre, o donde coincide con otro.
pub fn pasajes_de(
    id: u64,
    nombre: String,
    otro: Option<String>,
    hasta: Option<f64>,
    corregido: String,
) -> Resultado<String> {
    let doc = documento(id)?;
    json(&recorrido(id, &*doc)?.pasajes(
        &*doc,
        &nombre,
        otro.as_deref(),
        hasta,
        &ajustes(&corregido)?,
    )?)
}

/// Aplica una corrección a la lista de una edición y devuelve la nueva. Es la misma
/// función que usa el PC, así que al sincronizar los dos llegan a lo mismo.
pub fn corregir_nombre(corregido: String, nombre: String, cambio: String) -> Resultado<String> {
    let mut todos = ajustes(&corregido)?;
    if !mundo::corregir(&mut todos, &nombre, &leer::<NameChange>(&cambio)?) {
        return Err(invalido());
    }
    let mut lista: Vec<NombreCorregido> = todos
        .into_iter()
        .map(|(clave, a)| NombreCorregido {
            clave,
            une_a: match a {
                Ajuste::Unir(otra) => Some(otra),
                Ajuste::Ocultar => None,
            },
        })
        .collect();
    lista.sort_by(|a, b| a.clave.cmp(&b.clave));
    json(&lista)
}

/// Lo más lejos que se ha leído tras pasar de `desde` a `hasta`, para no contar de
/// un libro lo que todavía no se ha leído.
#[flutter_rust_bridge::frb(sync)]
pub fn avanzar(alcance: f64, desde: f64, hasta: f64) -> f64 {
    mundo::avanzar(alcance, desde, hasta)
}

#[derive(Deserialize)]
struct EntradaRetos {
    pasajes: Vec<serde_json::Value>,
    /// Pares de obra y título.
    titulos: Vec<(String, String)>,
    definiciones: Vec<serde_json::Value>,
}

/// Los que se entienden. Uno guardado por una versión anterior, con un Locator al que
/// le falta algo, no deja sin retos a los demás.
fn legibles<T: serde::de::DeserializeOwned>(lista: Vec<serde_json::Value>) -> Vec<T> {
    lista
        .into_iter()
        .filter_map(|v| serde_json::from_value(v).ok())
        .collect()
}

/// Una tanda de retos con lo que la persona marcó y consultó. Los compone el mismo
/// código que en el PC; aquí solo se le da con qué.
pub fn componer_retos(entrada: String, semilla: u32, limite: u32) -> Resultado<String> {
    let e: EntradaRetos = leer(&entrada)?;
    json(&retos::componer(
        legibles::<Pasaje>(e.pasajes),
        &e.titulos,
        legibles::<Definicion>(e.definiciones),
        u64::from(semilla),
        limite,
    ))
}

/// La versión del Locator que escribe este motor. Si no coincide con la del PC,
/// el teléfono no sincroniza posiciones.
#[flutter_rust_bridge::frb(sync)]
pub fn version_del_locator() -> u32 {
    nb_books_lector::reader::LOCATOR_VERSION
}

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn el_repaso_del_telefono_es_el_del_pc() {
        let entrada = r#"{"repeticiones":0,"intervaloDias":0,"facilidad":2.5,
            "venceEn":"2026-01-01T00:00:00.000Z","repasadaEn":null,
            "repasos":[["2026-01-01T10:00:00.000Z","good"],["2026-01-02T10:00:00.000Z","good"]]}"#;
        let salida: serde_json::Value =
            serde_json::from_str(&reproducir_repasos(entrada.to_owned()).expect("repaso"))
                .expect("json");
        assert_eq!(salida["repeticiones"], 2);
        assert_eq!(salida["intervaloDias"], 6);
        assert_eq!(salida["venceEn"], "2026-01-08T10:00:00.000Z");
    }

    #[test]
    fn corregir_un_nombre_se_acumula_y_se_deshace() {
        let quitar = corregir_nombre("[]".into(), "Pip".into(), r#"{"kind":"hide"}"#.into())
            .expect("quitar");
        assert_ne!(quitar, "[]");
        let otro = corregir_nombre(quitar, "Joe".into(), r#"{"kind":"hide"}"#.into())
            .expect("quitar otro");
        let lista: Vec<serde_json::Value> = serde_json::from_str(&otro).expect("json");
        assert_eq!(lista.len(), 2);
        let sin_pip =
            corregir_nombre(otro, "Pip".into(), r#"{"kind":"reset"}"#.into()).expect("deshacer");
        let lista: Vec<serde_json::Value> = serde_json::from_str(&sin_pip).expect("json");
        assert_eq!(lista.len(), 1);
        assert!(corregir_nombre("[]".into(), "Pip".into(), "no".into()).is_err());
    }

    #[test]
    fn los_retos_salen_de_lo_marcado_y_la_misma_semilla_da_los_mismos() {
        let vacia = r#"{"pasajes":[],"titulos":[],"definiciones":[]}"#;
        assert_eq!(componer_retos(vacia.into(), 1, 10).expect("nada"), "[]");
        let pasajes: Vec<serde_json::Value> = [
            "La lluvia golpeaba despacio los cristales mientras Matilda guardaba las cartas.",
            "Nadie recordaba cuándo habían apagado el faro ni quién conservaba la llave.",
            "El capitán prometió regresar antes del invierno, y todos fingieron creerle.",
            "Sobre la mesa quedaron dos tazas, un mapa doblado y una fotografía antigua.",
        ]
        .iter()
        .enumerate()
        .map(|(i, texto)| {
            serde_json::json!({"archivo": i.to_string(), "obra": i.to_string(),
                "texto": texto, "titulo": format!("Libro {i}"),
                "locator": {"href": "c", "mediaType": "application/xhtml+xml", "locations": {}}})
        })
        .collect();
        let titulos: Vec<(String, String)> = (0..4)
            .map(|i| (i.to_string(), format!("Libro {i}")))
            .collect();
        let entrada = serde_json::json!({"pasajes": pasajes, "titulos": titulos,
            "definiciones": []})
        .to_string();
        let uno = componer_retos(entrada.clone(), 7, 10).expect("retos");
        assert_ne!(uno, "[]");
        assert_eq!(uno, componer_retos(entrada, 7, 10).expect("los mismos"));

        // Uno ilegible se aparta y los demás siguen.
        let mut con_roto = pasajes;
        con_roto.push(serde_json::json!({"texto": "Sin sitio.", "locator": 3}));
        let entrada = serde_json::json!({"pasajes": con_roto, "titulos": titulos,
            "definiciones": []})
        .to_string();
        assert_eq!(uno, componer_retos(entrada, 7, 10).expect("sin el roto"));
    }

    #[test]
    fn sin_preparar_el_motor_no_abre_nada() {
        assert!(MOTOR.get().is_none() || abrir(String::new(), String::new()).is_err());
    }
}
