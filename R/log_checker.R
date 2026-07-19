#!/usr/bin/env Rscript

LOG_CHECKER_VERSION <- "1.0.0"
.REQUIRED_PACKAGES <- c("xml2", "rvest", "data.table", "htmltools")
.KNOWN_TYPES <- c("Error", "Warning", "Other", "User")
.ACTIONABLE_STATUSES <- c(
  "TOOL_PARSE_ERROR", "UNRECOGNIZED_HTML", "CONFLICT", "ERROR", "MIXED",
  "UNRECOGNIZED_TYPE", "WARNING", "OTHER", "USER"
)

.need_package <- function(package) {
  if (!requireNamespace(package, quietly = TRUE)) {
    stop(
      sprintf(
        "Required R package '%s' is not installed. Run R/install_packages.R first.",
        package
      ),
      call. = FALSE
    )
  }
}

check_dependencies <- function(include_testthat = FALSE) {
  packages <- .REQUIRED_PACKAGES
  if (isTRUE(include_testthat)) packages <- c(packages, "testthat")
  missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing)) {
    stop(
      paste0(
        "Missing required R package(s): ", paste(missing, collapse = ", "),
        ". Run R/install_packages.R first."
      ),
      call. = FALSE
    )
  }
  invisible(TRUE)
}

.this_script <- function() {
  args <- commandArgs(FALSE)
  hit <- grep("^--file=", args, value = TRUE)
  if (length(hit)) {
    return(normalizePath(sub("^--file=", "", hit[[1L]]), mustWork = FALSE))
  }
  if (!is.null(sys.frame(1)$ofile)) {
    return(normalizePath(sys.frame(1)$ofile, mustWork = FALSE))
  }
  normalizePath(getwd(), mustWork = FALSE)
}

log_checker_root <- function(hint = NULL) {
  starts <- c(hint, Sys.getenv("LOG_CHECKER_ROOT", ""), getwd())
  for (start in starts) {
    if (is.null(start) || !nzchar(start)) next
    current <- normalizePath(start, mustWork = FALSE)
    if (file.exists(current) && !dir.exists(current)) current <- dirname(current)
    for (i in seq_len(12L)) {
      if (file.exists(file.path(current, "R", "log_checker.R"))) return(current)
      parent <- dirname(current)
      if (identical(parent, current)) break
      current <- parent
    }
  }
  normalizePath(getwd(), mustWork = FALSE)
}

clean_input_path <- function(path) {
  path <- trimws(as.character(path))
  path <- sub('^"(.*)"$', "\\1", path)
  path <- sub("^'(.*)'$", "\\1", path)
  trimws(path)
}

.normalize_text <- function(value) {
  value <- as.character(value)
  value[is.na(value)] <- ""
  value <- gsub("\u00a0", " ", value, fixed = TRUE)
  value <- gsub("[\r\n\t]+", " ", value, perl = TRUE)
  value <- gsub(" {2,}", " ", value, perl = TRUE)
  trimws(value)
}

normalize_log_identity <- function(value) {
  value <- .normalize_text(value)
  value <- utils::URLdecode(value)
  value <- gsub("\\\\", "/", value)
  basename(value)
}

.encode_uri_path <- function(path) {
  parts <- strsplit(path, "/", fixed = TRUE)[[1L]]
  encoded <- vapply(
    parts,
    function(part) {
      if (grepl("^[A-Za-z]:$", part)) return(part)
      utils::URLencode(part, reserved = TRUE)
    },
    character(1)
  )
  paste(encoded, collapse = "/")
}

path_to_file_uri <- function(path) {
  path <- normalizePath(path, winslash = "/", mustWork = FALSE)
  path <- gsub("\\\\", "/", path)
  if (grepl("^//", path)) {
    return(paste0("file:", .encode_uri_path(path)))
  }
  if (grepl("^[A-Za-z]:/", path)) {
    return(paste0("file:///", .encode_uri_path(path)))
  }
  paste0("file://", .encode_uri_path(path))
}

.is_link_path <- function(paths, source_root) {
  if (!length(paths)) return(logical())

  link_targets <- Sys.readlink(paths)
  link_targets[is.na(link_targets)] <- ""
  detected <- nzchar(link_targets)

  # Sys.readlink() is unavailable on Windows. Current R resolves Windows
  # reparse-point targets in normalizePath(), so compare the canonical target
  # with the literal top-level path assembled from the already-canonical root.
  canonical <- vapply(
    paths,
    function(path) {
      tryCatch(
        normalizePath(path, winslash = "/", mustWork = TRUE),
        error = function(error) NA_character_
      )
    },
    character(1)
  )
  literal <- gsub(
    "\\\\",
    "/",
    file.path(source_root, basename(paths)),
    fixed = TRUE
  )
  if (.Platform$OS.type == "windows") {
    canonical <- tolower(canonical)
    literal <- tolower(literal)
  }
  detected | (!is.na(canonical) & canonical != literal)
}

discover_html_files <- function(source_root) {
  source_root <- clean_input_path(source_root)
  if (!nzchar(source_root)) stop("No source folder was provided.", call. = FALSE)
  if (!dir.exists(source_root)) {
    stop("Source folder not found: ", source_root, call. = FALSE)
  }
  source_root <- normalizePath(source_root, mustWork = TRUE)
  entries <- list.files(
    source_root,
    full.names = TRUE,
    recursive = FALSE,
    all.files = FALSE,
    no.. = TRUE
  )
  entries <- entries[file.exists(entries) & !dir.exists(entries)]
  if (length(entries)) {
    entries <- entries[!.is_link_path(entries, source_root)]
  }
  html <- entries[grepl("\\.html$", basename(entries), ignore.case = TRUE)]
  html <- sort(html, method = "radix")
  if (!length(html)) {
    stop("No top-level .html files were found in: ", source_root, call. = FALSE)
  }
  info <- file.info(html)
  data.table::data.table(
    source_root = source_root,
    path = normalizePath(html, mustWork = TRUE),
    relative_path = basename(html),
    basename = basename(html),
    size_bytes = as.numeric(info$size),
    modified_time = as.POSIXct(info$mtime)
  )
}

.new_stage_condition <- function(stage, parent) {
  structure(
    list(
      message = sprintf("[%s] %s", stage, conditionMessage(parent)),
      call = NULL,
      stage = stage,
      parent_class = class(parent)[[1L]],
      parent_message = conditionMessage(parent)
    ),
    class = c("log_checker_stage_error", "error", "condition")
  )
}

.stage_eval <- function(stage, expression) {
  forced <- getOption("log_checker.force_error_stage", "")
  if (nzchar(forced) && identical(forced, stage)) {
    stop(.new_stage_condition(stage, simpleError("Forced test failure")))
  }
  tryCatch(
    force(expression),
    error = function(error) {
      if (inherits(error, "log_checker_stage_error")) stop(error)
      stop(.new_stage_condition(stage, error))
    }
  )
}

.node_text <- function(node) {
  .normalize_text(rvest::html_text2(node))
}

.table_headers <- function(table_node) {
  headers <- rvest::html_elements(table_node, "thead th")
  if (!length(headers)) headers <- rvest::html_elements(table_node, "tr:first-child th")
  tolower(.node_text(headers))
}

.table_body_rows <- function(table_node) {
  rows <- rvest::html_elements(table_node, "tbody tr")
  if (!length(rows)) {
    rows <- rvest::html_elements(table_node, "tr")
    rows <- rows[vapply(rows, function(row) length(rvest::html_elements(row, "td")) > 0L,
                        logical(1))]
  }
  rows
}

.row_values <- function(row) {
  cells <- rvest::html_elements(row, "td")
  .node_text(cells)
}

.branch_context <- function(table_node) {
  branch <- xml2::xml_find_first(
    table_node,
    "ancestor::div[contains(concat(' ', normalize-space(@class), ' '), ' branch ')][1]"
  )
  if (inherits(branch, "xml_missing")) return("")
  tolower(.node_text(branch))
}

.classify_table <- function(table_node) {
  headers <- .table_headers(table_node)
  if (!length(headers)) return(NA_character_)
  if (identical(headers, tolower(c("Log File Name", "Error", "Warning", "Other", "User")))) {
    return("SUMMARY")
  }
  if (identical(headers, tolower(c("Log File Name", "Line Number", "MSGTYPE", "Log Message")))) {
    return("DETAIL")
  }
  if (identical(headers, "log file name") &&
      grepl("have no issues to be reported in this run", .branch_context(table_node),
            fixed = TRUE)) {
    return("NO_ISSUES")
  }
  NA_character_
}

.parse_integer_count <- function(value) {
  value <- .normalize_text(value)
  if (!grepl("^[0-9]+$", value)) return(NA_integer_)
  as.integer(value)
}

.parse_clean_table <- function(table_node, order) {
  values <- vapply(
    .table_body_rows(table_node),
    function(row) {
      cells <- .row_values(row)
      if (length(cells)) cells[[1L]] else ""
    },
    character(1)
  )
  values <- values[nzchar(values)]
  keys <- unname(vapply(values, normalize_log_identity, character(1)))
  list(
    type = "NO_ISSUES",
    order = order,
    logs = values,
    log_keys = keys,
    duplicate_keys = unique(keys[duplicated(keys)])
  )
}

.parse_summary_table <- function(table_node, order) {
  rows <- .table_body_rows(table_node)
  parsed <- lapply(rows, function(row) {
    cells <- .row_values(row)
    length(cells) <- 5L
    data.frame(
      log_name = cells[[1L]],
      log_key = normalize_log_identity(cells[[1L]]),
      error_count = .parse_integer_count(cells[[2L]]),
      warning_count = .parse_integer_count(cells[[3L]]),
      other_count = .parse_integer_count(cells[[4L]]),
      user_count = .parse_integer_count(cells[[5L]]),
      stringsAsFactors = FALSE
    )
  })
  data <- if (length(parsed)) data.table::rbindlist(parsed, fill = TRUE) else
    data.table::data.table(
      log_name = character(), log_key = character(), error_count = integer(),
      warning_count = integer(), other_count = integer(), user_count = integer()
    )
  list(type = "SUMMARY", order = order, data = data)
}

.parse_detail_table <- function(table_node, order) {
  rows <- .table_body_rows(table_node)
  current_log <- ""
  current_key <- ""
  parsed <- vector("list", length(rows))
  for (i in seq_along(rows)) {
    cells <- .row_values(rows[[i]])
    length(cells) <- 4L
    displayed_log <- .normalize_text(cells[[1L]])
    if (nzchar(displayed_log)) {
      current_log <- displayed_log
      current_key <- normalize_log_identity(displayed_log)
    }
    if (!nzchar(current_key)) {
      stop(
        sprintf("Detail row %d has no log identity to inherit.", i),
        call. = FALSE
      )
    }
    parsed[[i]] <- data.frame(
      log_name = current_log,
      log_key = current_key,
      line_number = .normalize_text(cells[[2L]]),
      message_type = .normalize_text(cells[[3L]]),
      message = .normalize_text(cells[[4L]]),
      detail_order = i,
      stringsAsFactors = FALSE
    )
  }
  data <- if (length(parsed)) data.table::rbindlist(parsed, fill = TRUE) else
    data.table::data.table(
      log_name = character(), log_key = character(), line_number = character(),
      message_type = character(), message = character(), detail_order = integer()
    )
  list(type = "DETAIL", order = order, data = data)
}

parse_checker_html <- function(path) {
  check_dependencies()
  document <- .stage_eval("read_html", xml2::read_html(path, options = c("RECOVER", "NOERROR")))
  tables <- .stage_eval("find_tables", rvest::html_elements(document, "table"))
  sections <- list()
  recognized <- 0L
  for (i in seq_along(tables)) {
    table_type <- .stage_eval("classify_tables", .classify_table(tables[[i]]))
    if (is.na(table_type)) next
    recognized <- recognized + 1L
    sections[[recognized]] <- switch(
      table_type,
      NO_ISSUES = .stage_eval("extract_clean_table", .parse_clean_table(tables[[i]], i)),
      SUMMARY = .stage_eval("extract_summary_table", .parse_summary_table(tables[[i]], i)),
      DETAIL = .stage_eval("extract_detail_table", .parse_detail_table(tables[[i]], i))
    )
  }
  list(document = document, sections = sections)
}

group_run_sections <- function(sections) {
  .stage_eval("group_runs", {
    if (!length(sections)) return(list(runs = list(), conflicts = character()))
    runs <- list()
    conflicts <- character()
    i <- 1L
    while (i <= length(sections)) {
      section <- sections[[i]]
      if (identical(section$type, "NO_ISSUES")) {
        runs[[length(runs) + 1L]] <- list(
          type = "clean", order = section$order, clean = section
        )
        i <- i + 1L
      } else if (identical(section$type, "SUMMARY") &&
                 i < length(sections) &&
                 identical(sections[[i + 1L]]$type, "DETAIL")) {
        runs[[length(runs) + 1L]] <- list(
          type = "issue",
          order = section$order,
          summary = section$data,
          detail = sections[[i + 1L]]$data
        )
        i <- i + 2L
      } else {
        conflicts <- c(
          conflicts,
          sprintf("Unmatched %s section at document table %d.", section$type, section$order)
        )
        runs[[length(runs) + 1L]] <- list(
          type = "conflict", order = section$order, section = section
        )
        i <- i + 1L
      }
    }
    list(runs = runs, conflicts = unique(conflicts))
  })
}

.known_type_name <- function(value) {
  index <- match(tolower(.normalize_text(value)), tolower(.KNOWN_TYPES))
  result <- rep(NA_character_, length(index))
  result[!is.na(index)] <- .KNOWN_TYPES[index[!is.na(index)]]
  result
}

.issue_keys <- function(run) {
  if (!identical(run$type, "issue")) return(character())
  summary <- run$summary
  summary_keys <- character()
  if (nrow(summary)) {
    count_cols <- c("error_count", "warning_count", "other_count", "user_count")
    has_issue <- apply(summary[, ..count_cols], 1L, function(row) {
      any(is.na(row)) || any(row > 0L, na.rm = TRUE)
    })
    summary_keys <- summary$log_key[has_issue]
  }
  detail_keys <- if (nrow(run$detail)) run$detail$log_key[nzchar(run$detail$message_type)] else
    character()
  unique(c(summary_keys, detail_keys))
}

.status_from_types <- function(types) {
  types <- unique(types[nzchar(types)])
  if (!length(types)) return("CONFLICT")
  known <- .known_type_name(types)
  contains_unknown <- any(is.na(known))
  normalized <- unique(c(known[!is.na(known)], if (contains_unknown) "UNRECOGNIZED_TYPE"))
  if (length(normalized) > 1L) return("MIXED")
  toupper(normalized[[1L]])
}

.evidence_for_run <- function(run, selected_keys = NULL) {
  summary <- data.table::copy(run$summary)
  detail <- data.table::copy(run$detail)
  if (!is.null(selected_keys)) {
    summary <- summary[log_key %in% selected_keys]
    detail <- detail[log_key %in% selected_keys]
  }
  notes <- character()
  if (nrow(summary) && any(!nzchar(summary$log_key))) {
    notes <- c(notes, "A Summary row has a blank Log File Name.")
  }
  if (nrow(detail) && any(!nzchar(detail$log_key))) {
    notes <- c(notes, "A Detail row has a blank Log File Name.")
  }
  duplicate_summary <- unique(summary$log_key[duplicated(summary$log_key) & nzchar(summary$log_key)])
  if (length(duplicate_summary)) {
    notes <- c(notes, paste0(
      "Duplicate Summary rows for log(s): ", paste(duplicate_summary, collapse = ", "), "."
    ))
  }
  count_cols <- c("error_count", "warning_count", "other_count", "user_count")
  if (nrow(summary) && any(is.na(as.matrix(summary[, ..count_cols])))) {
    notes <- c(notes, "One or more Summary counts are missing or non-numeric.")
  }

  summary_keys <- unique(summary$log_key[nzchar(summary$log_key)])
  detail_keys <- unique(detail$log_key[nzchar(detail$log_key)])
  missing_detail <- setdiff(summary_keys, detail_keys)
  missing_summary <- setdiff(detail_keys, summary_keys)
  if (length(missing_detail)) {
    nonzero <- summary[log_key %in% missing_detail,
                       rowSums(.SD, na.rm = TRUE) > 0L, .SDcols = count_cols]
    missing_detail <- summary[log_key %in% missing_detail][nonzero]$log_key
    if (length(missing_detail)) {
      notes <- c(
        notes,
        paste0("Summary has nonzero counts but no Detail rows for: ",
               paste(unique(missing_detail), collapse = ", "), ".")
      )
    }
  }
  if (length(missing_summary)) {
    notes <- c(
      notes,
      paste0("Detail contains log(s) absent from Summary: ",
             paste(missing_summary, collapse = ", "), ".")
    )
  }

  if (nrow(summary)) {
    for (known_type in .KNOWN_TYPES) {
      column <- paste0(tolower(known_type), "_count")
      for (key in summary_keys) {
        expected <- sum(summary[log_key == key][[column]], na.rm = TRUE)
        actual <- sum(
          detail$log_key == key &
            tolower(.normalize_text(detail$message_type)) == tolower(known_type)
        )
        if (!is.na(expected) && expected != actual) {
          notes <- c(
            notes,
            sprintf(
              "%s count mismatch for %s: Summary=%d, Detail=%d.",
              known_type, key, expected, actual
            )
          )
        }
      }
    }
  }

  counts <- setNames(integer(length(.KNOWN_TYPES)), .KNOWN_TYPES)
  if (nrow(summary)) {
    for (known_type in .KNOWN_TYPES) {
      column <- paste0(tolower(known_type), "_count")
      counts[[known_type]] <- sum(summary[[column]], na.rm = TRUE)
    }
  } else if (nrow(detail)) {
    known_detail <- .known_type_name(detail$message_type)
    for (known_type in .KNOWN_TYPES) counts[[known_type]] <- sum(known_detail == known_type, na.rm = TRUE)
  }

  raw_types <- character()
  for (known_type in .KNOWN_TYPES) {
    if (counts[[known_type]] > 0L) raw_types <- c(raw_types, known_type)
  }
  if (nrow(detail)) {
    detail_known <- .known_type_name(detail$message_type)
    raw_types <- c(raw_types, unique(detail$message_type[is.na(detail_known) &
                                                          nzchar(detail$message_type)]))
  }
  raw_types <- unique(raw_types)

  logs <- unique(c(summary$log_name[nzchar(summary$log_name)],
                   detail$log_name[nzchar(detail$log_name)]))
  details <- character()
  if (nrow(detail)) {
    details <- sprintf(
      "%s | %s | %s",
      detail$log_name,
      detail$message_type,
      detail$message
    )
  }
  status <- if (length(notes)) "CONFLICT" else .status_from_types(raw_types)
  list(
    status = status,
    logs = logs,
    issue_types = raw_types,
    error_count = unname(counts[["Error"]]),
    warning_count = unname(counts[["Warning"]]),
    other_count = unname(counts[["Other"]]),
    user_count = unname(counts[["User"]]),
    details = details,
    notes = unique(notes)
  )
}

.combine_evidence <- function(evidence) {
  if (!length(evidence)) {
    return(list(
      status = "CONFLICT", logs = character(), issue_types = character(),
      error_count = 0L, warning_count = 0L, other_count = 0L, user_count = 0L,
      details = character(), notes = "No actionable evidence could be selected."
    ))
  }
  notes <- unique(unlist(lapply(evidence, `[[`, "notes"), use.names = FALSE))
  types <- unique(unlist(lapply(evidence, `[[`, "issue_types"), use.names = FALSE))
  statuses <- vapply(evidence, `[[`, character(1), "status")
  status <- if (length(notes) || any(statuses == "CONFLICT")) "CONFLICT" else
    .status_from_types(types)
  list(
    status = status,
    logs = unique(unlist(lapply(evidence, `[[`, "logs"), use.names = FALSE)),
    issue_types = types,
    error_count = sum(vapply(evidence, `[[`, integer(1), "error_count")),
    warning_count = sum(vapply(evidence, `[[`, integer(1), "warning_count")),
    other_count = sum(vapply(evidence, `[[`, integer(1), "other_count")),
    user_count = sum(vapply(evidence, `[[`, integer(1), "user_count")),
    details = unlist(lapply(evidence, `[[`, "details"), use.names = FALSE),
    notes = notes
  )
}

.base_file_result <- function(file_row, scan_time) {
  list(
    html_file = file_row$basename,
    html_relative_path = file_row$relative_path,
    html_absolute_path = file_row$path,
    html_file_uri = path_to_file_uri(file_row$path),
    status = "",
    unresolved_log_count = 0L,
    unresolved_logs = "",
    error_count = 0L,
    warning_count = 0L,
    other_count = 0L,
    user_count = 0L,
    issue_types = "",
    issue_details = "",
    evidence_note = "",
    tool_error_stage = "",
    tool_error_class = "",
    tool_error_details = "",
    source_modified_time = format(file_row$modified_time, "%Y-%m-%d %H:%M:%S"),
    scan_timestamp = format(scan_time, "%Y-%m-%d %H:%M:%S"),
    tool_version = LOG_CHECKER_VERSION
  )
}

.apply_evidence <- function(result, evidence, unresolved_note = NULL) {
  result$status <- evidence$status
  result$unresolved_log_count <- length(evidence$logs)
  result$unresolved_logs <- paste(evidence$logs, collapse = "\n")
  result$error_count <- evidence$error_count
  result$warning_count <- evidence$warning_count
  result$other_count <- evidence$other_count
  result$user_count <- evidence$user_count
  result$issue_types <- paste(evidence$issue_types, collapse = "\n")
  result$issue_details <- paste(evidence$details, collapse = "\n")
  notes <- unique(c(unresolved_note, evidence$notes))
  result$evidence_note <- paste(notes[nzchar(notes)], collapse = "\n")
  result
}

resolve_report_status <- function(parsed, file_row, scan_time = Sys.time()) {
  .stage_eval("resolve_status", {
    result <- .base_file_result(file_row, scan_time)
    grouped <- group_run_sections(parsed$sections)
    if (!length(grouped$runs)) {
      result$status <- "UNRECOGNIZED_HTML"
      result$evidence_note <- paste0(
        "The tool read this HTML but did not recognize the expected SAS log-checker ",
        "headings and table headers."
      )
      return(result)
    }
    if (length(grouped$conflicts)) {
      result$status <- "CONFLICT"
      result$evidence_note <- paste(grouped$conflicts, collapse = "\n")
      return(result)
    }

    current <- grouped$runs[[1L]]
    if (identical(current$type, "conflict")) {
      result$status <- "CONFLICT"
      result$evidence_note <- "The newest report section could not be paired into a run."
      return(result)
    }
    if (identical(current$type, "issue")) {
      return(.apply_evidence(result, .evidence_for_run(current)))
    }

    clean_keys <- current$clean$log_keys
    duplicate_clean <- current$clean$duplicate_keys
    historical <- grouped$runs[-1L]
    issue_runs <- Filter(function(run) identical(run$type, "issue"), historical)
    if (!length(issue_runs)) {
      if (length(duplicate_clean)) {
        result$status <- "CONFLICT"
        result$evidence_note <- paste0(
          "Duplicate log identity in newest clean list: ",
          paste(duplicate_clean, collapse = ", "), "."
        )
      } else {
        result$status <- "CLEAN"
        result$evidence_note <- "Newest run explicitly reports no issues."
      }
      return(result)
    }

    all_issue_keys <- unique(unlist(lapply(issue_runs, .issue_keys), use.names = FALSE))
    exact_unresolved <- setdiff(all_issue_keys, clean_keys)
    case_ambiguities <- character()
    for (key in exact_unresolved) {
      match_case <- clean_keys[tolower(clean_keys) == tolower(key)]
      if (length(match_case)) {
        case_ambiguities <- c(
          case_ambiguities,
          sprintf("Case-only log identity mismatch: newest clean '%s' vs history '%s'.",
                  match_case[[1L]], key)
        )
      }
    }
    if (!length(exact_unresolved)) {
      result$status <- if (length(duplicate_clean)) "CONFLICT" else "RESOLVED_HISTORY"
      result$evidence_note <- if (length(duplicate_clean)) {
        paste0("Duplicate log identity in newest clean list: ",
               paste(duplicate_clean, collapse = ", "), ".")
      } else {
        "Every historical non-clean log is explicitly listed as clean in the newest run."
      }
      return(result)
    }

    selected <- list()
    seen <- character()
    for (run in issue_runs) {
      keys <- intersect(.issue_keys(run), exact_unresolved)
      keys <- setdiff(keys, seen)
      if (!length(keys)) next
      selected[[length(selected) + 1L]] <- .evidence_for_run(run, keys)
      seen <- c(seen, keys)
      if (all(exact_unresolved %in% seen)) break
    }
    evidence <- .combine_evidence(selected)
    unresolved_note <- c(
      sprintf(
        "%s: Not listed as clean in the most recent run; unresolved.",
        exact_unresolved
      ),
      case_ambiguities
    )
    if (length(case_ambiguities)) evidence$status <- "CONFLICT"
    if (length(duplicate_clean)) {
      evidence$status <- "CONFLICT"
      unresolved_note <- c(
        unresolved_note,
        paste0("Duplicate log identity in newest clean list: ",
               paste(duplicate_clean, collapse = ", "), ".")
      )
    }
    .apply_evidence(result, evidence, unresolved_note)
  })
}

.tool_error_result <- function(file_row, error, scan_time) {
  result <- .base_file_result(file_row, scan_time)
  result$status <- "TOOL_PARSE_ERROR"
  if (inherits(error, "log_checker_stage_error")) {
    result$tool_error_stage <- error$stage
    result$tool_error_class <- error$parent_class
    result$tool_error_details <- error$parent_message
  } else {
    result$tool_error_stage <- "analyze_file"
    result$tool_error_class <- class(error)[[1L]]
    result$tool_error_details <- conditionMessage(error)
  }
  result$evidence_note <- paste0(
    "The tool could not classify this HTML. Treat this as a parser/tool limitation ",
    "and review the linked source HTML manually."
  )
  result
}

analyze_html_file <- function(file_row, scan_time = Sys.time()) {
  tryCatch(
    {
      parsed <- parse_checker_html(file_row$path)
      resolve_report_status(parsed, file_row, scan_time)
    },
    error = function(error) .tool_error_result(file_row, error, scan_time)
  )
}

analyze_html_folder <- function(source_root, scan_time = Sys.time(), progress = FALSE) {
  check_dependencies()
  files <- discover_html_files(source_root)
  results <- vector("list", nrow(files))
  for (i in seq_len(nrow(files))) {
    if (isTRUE(progress)) {
      cat(sprintf("  [%d/%d] %s\n", i, nrow(files), files$basename[[i]]))
    }
    results[[i]] <- analyze_html_file(files[i], scan_time)
  }
  result_table <- data.table::rbindlist(results, fill = TRUE)
  list(
    source_root = files$source_root[[1L]],
    scan_time = scan_time,
    files = files,
    results = result_table
  )
}

is_actionable_status <- function(status) status %in% .ACTIONABLE_STATUSES

run_totals <- function(run) {
  statuses <- run$results$status
  list(
    reviewed = length(statuses),
    actionable = sum(is_actionable_status(statuses)),
    resolved = sum(statuses == "RESOLVED_HISTORY"),
    clean = sum(statuses == "CLEAN"),
    tool_problem = sum(statuses %in% c(
      "TOOL_PARSE_ERROR", "UNRECOGNIZED_HTML", "CONFLICT"
    ))
  )
}

run_exit_code <- function(run) {
  statuses <- run$results$status
  if (any(statuses %in% c("TOOL_PARSE_ERROR", "UNRECOGNIZED_HTML", "CONFLICT"))) {
    return(3L)
  }
  if (any(is_actionable_status(statuses))) return(1L)
  0L
}

.unique_run_location <- function(root, scan_time) {
  output_root <- file.path(root, "outputs")
  dir.create(output_root, recursive = TRUE, showWarnings = FALSE)
  base_stamp <- format(scan_time, "%Y%m%d_%H%M%S")
  stamp <- base_stamp
  index <- 0L
  while (dir.exists(file.path(output_root, stamp))) {
    index <- index + 1L
    stamp <- sprintf("%s_%03d", base_stamp, index)
  }
  list(stamp = stamp, directory = file.path(output_root, stamp))
}

.csv_table <- function(run) {
  results <- run$results
  data.table::data.table(
    `Run Timestamp` = results$scan_timestamp,
    `Source Folder` = run$source_root,
    `HTML File` = results$html_file,
    `HTML Path` = results$html_absolute_path,
    `HTML Link` = results$html_file_uri,
    Status = results$status,
    `Affected Logs` = results$unresolved_logs,
    `Issue Types` = results$issue_types,
    `Error Count` = results$error_count,
    `Warning Count` = results$warning_count,
    `Other Count` = results$other_count,
    `User Count` = results$user_count,
    `Issue Details` = results$issue_details,
    `Resolution/Consistency Note` = results$evidence_note,
    `Tool Error Stage` = results$tool_error_stage,
    `Tool Error Class` = results$tool_error_class,
    `Tool Error Details` = results$tool_error_details,
    `Expected/Unexpected` = "",
    Comments = "",
    check.names = FALSE
  )
}

write_csv_audit <- function(run, path) {
  .need_package("data.table")
  data <- .csv_table(run)
  connection <- file(path, open = "wb")
  on.exit(close(connection), add = TRUE)
  writeBin(as.raw(c(0xEF, 0xBB, 0xBF)), connection)
  close(connection)
  on.exit(NULL, add = FALSE)
  data.table::fwrite(
    data,
    path,
    append = TRUE,
    col.names = TRUE,
    na = "",
    bom = FALSE
  )
  invisible(path)
}

.html_count_cells <- function(row) {
  sprintf(
    "E:%d  W:%d  O:%d  U:%d",
    row$error_count, row$warning_count, row$other_count, row$user_count
  )
}

.html_result_row <- function(row, include_details = TRUE) {
  detail_parts <- c(
    row$issue_details,
    if (nzchar(row$tool_error_stage)) paste0("Stage: ", row$tool_error_stage) else "",
    if (nzchar(row$tool_error_class)) paste0("Class: ", row$tool_error_class) else "",
    if (nzchar(row$tool_error_details)) paste0("Tool error: ", row$tool_error_details) else ""
  )
  details_text <- paste(detail_parts[nzchar(detail_parts)], collapse = "\n")
  detail_tag <- if (isTRUE(include_details) && nzchar(details_text)) {
    htmltools::tags$details(
      htmltools::tags$summary("View details"),
      htmltools::tags$pre(details_text)
    )
  } else {
    ""
  }
  htmltools::tags$tr(
    class = paste0("status-", tolower(row$status)),
    htmltools::tags$td(
      htmltools::tags$a(
        href = row$html_file_uri,
        target = "_blank",
        rel = "noopener",
        row$html_file
      )
    ),
    htmltools::tags$td(row$status),
    htmltools::tags$td(class = "preline", row$unresolved_logs),
    htmltools::tags$td(class = "preline", row$issue_types),
    htmltools::tags$td(.html_count_cells(row)),
    htmltools::tags$td(
      class = "note",
      htmltools::tags$div(class = "preline", row$evidence_note),
      detail_tag
    )
  )
}

write_html_report <- function(run, path) {
  .need_package("htmltools")
  totals <- run_totals(run)
  actionable <- run$results[is_actionable_status(status)]
  complete <- run$results[!is_actionable_status(status)]
  if (nrow(actionable)) {
    actionable[, rank := match(status, .ACTIONABLE_STATUSES)]
    data.table::setorder(actionable, rank, html_file)
    actionable[, rank := NULL]
  }
  status_class <- if (totals$tool_problem > 0L) "problem" else
    if (totals$actionable > 0L) "actionable" else "clean"
  overall <- if (status_class == "problem") {
    "REVIEW REQUIRED — tool/parser or consistency problem detected"
  } else if (status_class == "actionable") {
    "ACTION REQUIRED — one or more non-clean checker reports"
  } else {
    "NO ACTIONABLE CHECKER REPORTS"
  }

  action_rows <- if (nrow(actionable)) {
    lapply(seq_len(nrow(actionable)), function(i) .html_result_row(actionable[i]))
  } else {
    list(htmltools::tags$tr(
      htmltools::tags$td(
        colspan = "6",
        class = "empty",
        "No actionable, conflicting, unrecognized, or tool-error HTML files."
      )
    ))
  }
  complete_rows <- if (nrow(complete)) {
    lapply(seq_len(nrow(complete)), function(i) .html_result_row(complete[i], FALSE))
  } else {
    list(htmltools::tags$tr(
      htmltools::tags$td(colspan = "6", class = "empty", "No clean/resolved files.")
    ))
  }

  css <- "
    :root { color-scheme: light; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; }
    body { margin: 2rem; color: #1f2937; background: #f8fafc; }
    h1, h2 { color: #17365d; }
    .banner { padding: 1rem 1.2rem; border-radius: .5rem; font-weight: 700; margin: 1rem 0; }
    .banner.clean { background: #dcfce7; border: 1px solid #16a34a; }
    .banner.actionable { background: #fef3c7; border: 1px solid #d97706; }
    .banner.problem { background: #fee2e2; border: 1px solid #dc2626; }
    .meta, .totals { display: grid; grid-template-columns: repeat(auto-fit, minmax(12rem, 1fr)); gap: .6rem; }
    .card { background: white; border: 1px solid #cbd5e1; border-radius: .4rem; padding: .75rem; }
    table { width: 100%; border-collapse: collapse; background: white; margin-bottom: 2rem; }
    th, td { border: 1px solid #cbd5e1; padding: .55rem; text-align: left; vertical-align: top; }
    th { background: #e2e8f0; }
    tr.status-error, tr.status-conflict, tr.status-tool_parse_error { background: #fff1f2; }
    tr.status-warning, tr.status-mixed, tr.status-unrecognized_type { background: #fffbeb; }
    tr.status-other, tr.status-user, tr.status-unrecognized_html { background: #fff7ed; }
    .preline, pre { white-space: pre-wrap; overflow-wrap: anywhere; margin: .35rem 0; }
    .note { min-width: 18rem; }
    .empty { text-align: center; color: #475569; }
    a { color: #0b57d0; }
    footer { color: #475569; font-size: .9rem; margin-top: 2rem; }
  "
  page <- htmltools::tagList(
    htmltools::tags$head(
      htmltools::tags$meta(charset = "utf-8"),
      htmltools::tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
      htmltools::tags$title("SAS Log Checker Review"),
      htmltools::tags$style(htmltools::HTML(css))
    ),
    htmltools::tags$body(
      htmltools::tags$h1("SAS Log Checker Review"),
      htmltools::tags$div(class = paste("banner", status_class), overall),
      htmltools::tags$div(
        class = "meta",
        htmltools::tags$div(class = "card", htmltools::tags$strong("Run timestamp"), htmltools::tags$br(),
                            format(run$scan_time, "%Y-%m-%d %H:%M:%S")),
        htmltools::tags$div(class = "card", htmltools::tags$strong("Source folder"), htmltools::tags$br(),
                            run$source_root),
        htmltools::tags$div(class = "card", htmltools::tags$strong("User / host"), htmltools::tags$br(),
                            paste(Sys.info()[["user"]], Sys.info()[["nodename"]], sep = " @ ")),
        htmltools::tags$div(class = "card", htmltools::tags$strong("Tool version"), htmltools::tags$br(),
                            LOG_CHECKER_VERSION)
      ),
      htmltools::tags$h2("Run totals"),
      htmltools::tags$div(
        class = "totals",
        htmltools::tags$div(class = "card", paste("HTML reviewed:", totals$reviewed)),
        htmltools::tags$div(class = "card", paste("Actionable:", totals$actionable)),
        htmltools::tags$div(class = "card", paste("Resolved history:", totals$resolved)),
        htmltools::tags$div(class = "card", paste("Clean:", totals$clean)),
        htmltools::tags$div(class = "card", paste("Tool/consistency problems:", totals$tool_problem))
      ),
      htmltools::tags$h2("Actionable reports"),
      htmltools::tags$table(
        htmltools::tags$thead(htmltools::tags$tr(
          htmltools::tags$th("HTML file"),
          htmltools::tags$th("Status"),
          htmltools::tags$th("Affected logs"),
          htmltools::tags$th("Issue types"),
          htmltools::tags$th("Counts"),
          htmltools::tags$th("Resolution / details")
        )),
        htmltools::tags$tbody(action_rows)
      ),
      htmltools::tags$h2("Complete review appendix — clean and resolved"),
      htmltools::tags$table(
        htmltools::tags$thead(htmltools::tags$tr(
          htmltools::tags$th("HTML file"),
          htmltools::tags$th("Status"),
          htmltools::tags$th("Affected logs"),
          htmltools::tags$th("Issue types"),
          htmltools::tags$th("Counts"),
          htmltools::tags$th("Resolution note")
        )),
        htmltools::tags$tbody(complete_rows)
      ),
      htmltools::tags$footer(
        "The selected source folder was read only. This report and its CSV companion ",
        "were written inside the Log Checker tool's outputs folder."
      )
    )
  )
  rendered <- htmltools::renderTags(page)
  document <- paste0(
    "<!doctype html>\n<html>\n<head>\n",
    rendered$head,
    "\n</head>\n",
    rendered$html,
    "\n</html>\n"
  )
  writeLines(document, path, useBytes = TRUE)
  invisible(path)
}

archive_run_outputs <- function(run, root) {
  root <- normalizePath(root, mustWork = FALSE)
  location <- .unique_run_location(root, run$scan_time)
  dir.create(location$directory, recursive = TRUE, showWarnings = FALSE)
  final_html <- file.path(
    location$directory,
    sprintf("log_check_%s.html", location$stamp)
  )
  final_csv <- file.path(
    location$directory,
    sprintf("log_check_%s.csv", location$stamp)
  )
  temp_html <- file.path(location$directory, ".log_check.tmp.html")
  temp_csv <- file.path(location$directory, ".log_check.tmp.csv")
  success <- FALSE
  on.exit({
    if (!success) {
      unlink(c(temp_html, temp_csv), force = TRUE)
      if (dir.exists(location$directory) &&
          !length(list.files(location$directory, all.files = TRUE, no.. = TRUE))) {
        unlink(location$directory, recursive = TRUE, force = TRUE)
      }
    }
  }, add = TRUE)
  write_html_report(run, temp_html)
  write_csv_audit(run, temp_csv)
  if (!file.rename(temp_html, final_html)) stop("Could not finalize HTML report.", call. = FALSE)
  if (!file.rename(temp_csv, final_csv)) stop("Could not finalize CSV audit.", call. = FALSE)
  success <- TRUE
  run$html_output <- normalizePath(final_html, mustWork = TRUE)
  run$csv_output <- normalizePath(final_csv, mustWork = TRUE)
  run$output_directory <- normalizePath(location$directory, mustWork = TRUE)
  run
}

print_terminal_report <- function(run) {
  totals <- run_totals(run)
  cat("\n============================================================\n")
  cat("SAS Log Checker Review - results\n")
  cat("============================================================\n")
  cat("Source folder: ", run$source_root, "\n\n", sep = "")
  cat(sprintf("  HTML files reviewed:       %d\n", totals$reviewed))
  cat(sprintf("  Actionable HTML files:     %d\n", totals$actionable))
  cat(sprintf("  Resolved HTML files:       %d\n", totals$resolved))
  cat(sprintf("  Clean HTML files:          %d\n", totals$clean))
  cat(sprintf("  Tool errors/unrecognized:  %d\n", totals$tool_problem))

  actionable <- run$results[is_actionable_status(status)]
  cat("\nACTIONABLE REPORTS\n")
  cat("------------------\n")
  if (!nrow(actionable)) {
    cat("None.\n")
  } else {
    for (i in seq_len(nrow(actionable))) {
      row <- actionable[i]
      cat(sprintf("\n[%s] %s\n", row$status, row$html_file))
      cat("  Open: ", row$html_file_uri, "\n", sep = "")
      if (nzchar(row$unresolved_logs)) {
        cat("  Affected logs:\n")
        cat(paste0("    ", strsplit(row$unresolved_logs, "\n", fixed = TRUE)[[1L]], "\n"),
            sep = "")
      }
      cat(sprintf(
        "  Counts: Error=%d Warning=%d Other=%d User=%d\n",
        row$error_count, row$warning_count, row$other_count, row$user_count
      ))
      if (nzchar(row$evidence_note)) {
        cat("  Note: ", gsub("\n", "\n        ", row$evidence_note, fixed = TRUE), "\n", sep = "")
      }
      if (identical(row$status, "TOOL_PARSE_ERROR")) {
        cat("  Tool error stage: ", row$tool_error_stage, "\n", sep = "")
        cat("  Tool error class: ", row$tool_error_class, "\n", sep = "")
        cat("  Tool error details: ", row$tool_error_details, "\n", sep = "")
      }
    }
  }
  cat("\nHTML report: ", run$html_output, "\n", sep = "")
  cat("CSV audit:   ", run$csv_output, "\n", sep = "")
  cat("Source folder was read only.\n")
  invisible(run)
}

execute_log_check <- function(source_root, root = log_checker_root(), progress = TRUE,
                              console = TRUE, scan_time = Sys.time()) {
  run <- analyze_html_folder(source_root, scan_time = scan_time, progress = progress)
  run <- archive_run_outputs(run, root)
  if (isTRUE(console)) print_terminal_report(run)
  run
}
