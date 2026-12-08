/// PHP anahtar kelimeleri, sabitleri, fonksiyonları ve kod parçacıkları.
class PhpLanguage {
  static const keywords = <String>{
    'abstract', 'and', 'array', 'as', 'break', 'callable', 'case', 'catch', 'class', 'clone', 'const',
    'continue', 'declare', 'default', 'do', 'echo', 'else', 'elseif', 'empty', 'enddeclare', 'endfor',
    'endforeach', 'endif', 'endswitch', 'endwhile', 'enum', 'eval', 'exit', 'die', 'extends', 'final',
    'finally', 'fn', 'for', 'foreach', 'function', 'global', 'goto', 'if', 'implements', 'include',
    'include_once', 'instanceof', 'insteadof', 'interface', 'isset', 'list', 'match', 'namespace', 'new',
    'or', 'print', 'private', 'protected', 'public', 'readonly', 'require', 'require_once', 'return',
    'static', 'switch', 'throw', 'trait', 'try', 'unset', 'use', 'var', 'while', 'xor', 'yield',
    'self', 'parent', 'int', 'float', 'bool', 'string', 'void', 'mixed', 'never', 'object', 'iterable',
  };

  static const constants = <String>{
    'true', 'false', 'null', '__class__', '__dir__', '__file__', '__function__', '__line__', '__method__',
    '__namespace__', '__trait__', 'php_eol', 'php_version', 'php_int_max', 'e_all', 'e_error', 'e_warning',
  };

  static const functions = <String>[
    // string
    'strlen', 'str_replace', 'str_contains', 'str_starts_with', 'str_ends_with', 'substr', 'strpos',
    'stripos', 'strrpos', 'strtolower', 'strtoupper', 'ucfirst', 'ucwords', 'lcfirst', 'trim', 'ltrim',
    'rtrim', 'explode', 'implode', 'sprintf', 'printf', 'number_format', 'nl2br', 'htmlspecialchars',
    'htmlentities', 'html_entity_decode', 'strip_tags', 'addslashes', 'stripslashes', 'str_pad',
    'str_repeat', 'str_split', 'strrev', 'wordwrap', 'md5', 'sha1', 'hash', 'base64_encode',
    'base64_decode', 'urlencode', 'urldecode', 'rawurlencode', 'http_build_query', 'mb_strlen',
    'mb_substr', 'mb_strtolower', 'mb_strtoupper', 'preg_match', 'preg_match_all', 'preg_replace',
    'preg_replace_callback', 'preg_split', 'preg_quote', 'similar_text', 'levenshtein', 'uniqid',
    // array
    'count', 'array_push', 'array_pop', 'array_shift', 'array_unshift', 'array_merge', 'array_map',
    'array_filter', 'array_reduce', 'array_keys', 'array_values', 'array_key_exists', 'array_search',
    'array_slice', 'array_splice', 'array_unique', 'array_reverse', 'array_column', 'array_combine',
    'array_flip', 'array_fill', 'array_diff', 'array_intersect', 'array_sum', 'array_key_first',
    'array_key_last', 'in_array', 'sort', 'rsort', 'usort', 'uasort', 'uksort', 'ksort', 'krsort',
    'asort', 'arsort', 'range', 'compact', 'extract', 'shuffle', 'array_rand', 'array_chunk',
    // types & vars
    'is_array', 'is_string', 'is_int', 'is_numeric', 'is_bool', 'is_null', 'is_object', 'is_callable',
    'intval', 'floatval', 'strval', 'boolval', 'gettype', 'settype', 'var_dump', 'print_r', 'var_export',
    'serialize', 'unserialize', 'json_encode', 'json_decode', 'json_last_error_msg',
    // math
    'abs', 'ceil', 'floor', 'round', 'max', 'min', 'pow', 'sqrt', 'rand', 'mt_rand', 'random_int',
    'intdiv', 'fmod',
    // date
    'date', 'time', 'mktime', 'strtotime', 'checkdate', 'date_default_timezone_set', 'microtime',
    // files
    'file_exists', 'file_get_contents', 'file_put_contents', 'fopen', 'fclose', 'fread', 'fwrite',
    'fgets', 'feof', 'file', 'unlink', 'mkdir', 'rmdir', 'is_dir', 'is_file', 'scandir', 'glob',
    'basename', 'dirname', 'pathinfo', 'realpath', 'filesize', 'filemtime', 'copy', 'rename',
    'move_uploaded_file', 'is_uploaded_file', 'tempnam', 'sys_get_temp_dir',
    // http / session
    'header', 'headers_sent', 'setcookie', 'session_start', 'session_destroy', 'session_id',
    'session_regenerate_id', 'http_response_code', 'filter_var', 'filter_input', 'ob_start',
    'ob_get_clean', 'ob_end_flush', 'error_reporting', 'ini_set', 'set_error_handler',
    'set_exception_handler', 'trigger_error', 'error_log', 'define', 'defined', 'constant',
    'function_exists', 'class_exists', 'method_exists', 'property_exists', 'call_user_func',
    'call_user_func_array', 'func_get_args', 'spl_autoload_register', 'password_hash',
    'password_verify', 'random_bytes', 'bin2hex', 'hex2bin', 'sleep', 'usleep', 'exit',
    // db
    'mysqli_connect', 'mysqli_query', 'mysqli_fetch_assoc', 'mysqli_real_escape_string',
    'mysqli_close', 'mysqli_error', 'mysqli_num_rows', 'mysqli_insert_id', 'curl_init', 'curl_setopt',
    'curl_exec', 'curl_close', 'curl_error', 'mail',
  ];

  static const classes = <String>[
    'PDO', 'PDOException', 'PDOStatement', 'Exception', 'Throwable', 'Error', 'TypeError',
    'InvalidArgumentException', 'RuntimeException', 'DateTime', 'DateTimeImmutable', 'DateInterval',
    'DateTimeZone', 'ArrayObject', 'ArrayIterator', 'stdClass', 'Closure', 'Generator', 'mysqli',
    'SplObjectStorage', 'JsonSerializable', 'Countable', 'IteratorAggregate', 'Stringable',
  ];

  static const superGlobals = <String>[
    r'$_GET', r'$_POST', r'$_REQUEST', r'$_SERVER', r'$_SESSION', r'$_COOKIE', r'$_FILES', r'$_ENV',
    r'$GLOBALS', r'$this',
  ];

  /// Kod parçacıkları. `|` imlecin duracağı yerdir.
  static const snippets = <String, String>{
    'php': '<?php\n\n|\n',
    'if': 'if (|) {\n    \n}',
    'ifelse': 'if (|) {\n    \n} else {\n    \n}',
    'foreach': 'foreach (\$| as \$key => \$value) {\n    \n}',
    'for': 'for (\$i = 0; \$i < |; \$i++) {\n    \n}',
    'while': 'while (|) {\n    \n}',
    'function': 'function |()\n{\n    \n}',
    'fn': 'fn(\$x) => |',
    'class': 'class |\n{\n    public function __construct()\n    {\n        \n    }\n}',
    'try': 'try {\n    |\n} catch (Exception \$e) {\n    echo \$e->getMessage();\n}',
    'switch': 'switch (|) {\n    case 1:\n        break;\n    default:\n        break;\n}',
    'match': 'match (|) {\n    default => null,\n}',
    'pdo': '\$pdo = new PDO(\'mysql:host=localhost;dbname=|;charset=utf8mb4\', \'user\', \'pass\', [\n    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,\n]);',
    'echo': 'echo |;',
    'html5': '<!DOCTYPE html>\n<html lang="tr">\n<head>\n    <meta charset="UTF-8">\n    <title>|</title>\n</head>\n<body>\n\n</body>\n</html>',
  };
}
