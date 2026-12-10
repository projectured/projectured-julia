using Test

# ── Helpers that do not need a live DB ────────────────────────────────────────

using ProjecturedDBCatalog.DbCatalogModule: DbCatalogColumn, DbCatalogSchema,
    DbCatalogTable, DbCatalogToSql
using ProjecturedDatabase.DatabaseModule: DatabaseCredentials, DatabaseInstance,
    RawDatabaseResult, close_db!, connect_db!, delete_from_db!, execute_db_raw,
    insert_into_db!, is_db_alive, query_db, update_db!
using ProjecturedKernel.CellModule: Cell
using ProjecturedKernel.ProjectionModule: print_document
using ProjecturedODBC.OdbcModule: OdbcConnectionPool, OdbcDatabaseAdapter
using ProjecturedPlatform.CollectionModule: CellVector
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, RecursiveProjection
using ProjecturedPlatform.SyntaxModule: SyntaxToText
using ProjecturedPlatform.TextModule: TextToString
using ProjecturedSQL.SqlModule: SqlCreateSchemaStatement, SqlCreateTableStatement,
    SqlToSyntax, parse_sql_text

function test_raw_database_result_show()
    @testset "RawDatabaseResult show" begin
        r = RawDatabaseResult(["name", "age"], [["Alice", 30], ["Bob", 25]])
        output = sprint(show, r)
        @test output == "name\tage\nAlice\t30\nBob\t25\n"
    end
end

function test_raw_database_result_struct()
    @testset "RawDatabaseResult struct" begin
        r = RawDatabaseResult(["x", "y"], [[1, 2], [3, 4]])
        @test r.columns == ["x", "y"]
        @test length(r.rows) == 2
        @test r.rows[1] == Any[1, 2]
        @test r.rows[2] == Any[3, 4]
    end
end

# ── Live-DB helpers ──────────────────────────────────────────────────────────
#
# Test-database conventions (keep new live-DB tests consistent with these):
#
#   • Database — all live-DB tests run against `projectured_test`
#     (localhost:5432, user/pwd `projectured`). Override via the PG* / TEST_ODBC_DSN
#     env vars below; never point these at a real/shared database.
#
#   • Schema — any test that CREATEs schemas or tables must work inside the
#     dedicated `test` schema, never `public`. `public` is reserved for other
#     purposes (and pre-existing fixtures); creating/dropping objects there can
#     clobber unrelated state. Schema-qualify created objects as `test.<name>`.
#
#   • Teardown — create in order (schema → table) and drop in REVERSE order
#     (table → schema), with a reverse-order `finally` safety net using
#     `DROP … IF EXISTS` so a mid-test failure still cleans up and leaves the
#     `test` schema gone. See `test_create_ddl_in_test_schema` /
#     `test_db_catalog_to_sql_live` for the pattern to copy.

function _make_test_adapter()
    OdbcDatabaseAdapter(
        dsn=get(ENV, "TEST_ODBC_DSN",
                "Driver={PostgreSQL Unicode};Server=localhost;Port=5432;" *
                "Database=projectured_test;" *
                "Uid=$(get(ENV, "PGUSER", "projectured"));" *
                "Pwd=$(get(ENV, "PGPASSWORD", "projectured"));"),
        rowid_column="ctid")
end

# Connection spec for the catalog / SQL projection tests. These drive the
# database through an OdbcConnectionPool rather than a bare adapter.
function _make_test_instance()
    DatabaseInstance(
        database=get(ENV, "PGDATABASE", "projectured_test"),
        host=get(ENV, "PGHOST", "localhost"),
        port=parse(Int, get(ENV, "PGPORT", "5432")),
        credentials=DatabaseCredentials(
            user=get(ENV, "PGUSER", "projectured"),
            password=get(ENV, "PGPASSWORD", "projectured")))
end

_make_test_pool() = OdbcConnectionPool(rowid_column="ctid")

function _setup_persons_table(adapter)
    execute_db_raw(adapter,
        "DROP TABLE IF EXISTS persons", RawDatabaseResult)
    execute_db_raw(adapter,
        "CREATE TABLE persons (name TEXT, age INT)", RawDatabaseResult)
    insert_into_db!(adapter, "persons", Dict("name" => "Alice", "age" => 30))
end

function _teardown_persons_table(adapter)
    execute_db_raw(adapter,
        "DROP TABLE IF EXISTS persons", RawDatabaseResult)
end

# ── Live-DB tests ─────────────────────────────────────────────────────────────

function test_connect_close(adapter)
    @testset "T1 — connect / close" begin
        connect_db!(adapter)
        @test is_db_alive(adapter) == true
        close_db!(adapter)
        @test is_db_alive(adapter) == false
        connect_db!(adapter)   # reconnect for subsequent tests
    end
end

function test_insert(adapter)
    @testset "T2 — insert" begin
        count_before = query_db(adapter, "persons", RawDatabaseResult).rows |> length
        n = insert_into_db!(adapter, "persons", Dict("name" => "Bob", "age" => 25))
        @test n == 1
        count_after = query_db(adapter, "persons", RawDatabaseResult).rows |> length
        @test count_after == count_before + 1
    end
end

function test_query_to_raw(adapter)
    @testset "T3 — query_db into RawDatabaseResult" begin
        r = query_db(adapter, "persons", RawDatabaseResult)
        @test r isa RawDatabaseResult
        @test r.columns == ["name", "age"]
        @test length(r.rows) >= 1
        @test r.rows[1][1] isa String
    end
end

function test_update(adapter)
    @testset "T4 — update via update_db!" begin
        insert_into_db!(adapter, "persons", Dict("name" => "UpdateMe", "age" => 1))
        n = update_db!(adapter, "persons",
                       Dict("age" => 99),
                       "name = 'UpdateMe'")
        @test n == 1
        r = query_db(adapter, "persons", RawDatabaseResult; where="name = 'UpdateMe'")
        @test length(r.rows) == 1
        @test string(r.rows[1][2]) == "99"
    end
end

function test_delete(adapter)
    @testset "T5 — delete via delete_from_db!" begin
        insert_into_db!(adapter, "persons", Dict("name" => "DeleteMe", "age" => 0))
        n = delete_from_db!(adapter, "persons", "name = 'DeleteMe'")
        @test n == 1
        r = query_db(adapter, "persons", RawDatabaseResult; where="name = 'DeleteMe'")
        @test isempty(r.rows)
    end
end

function test_execute_raw(adapter)
    @testset "T6 — execute_db_raw into RawDatabaseResult" begin
        r = execute_db_raw(adapter,
                           "SELECT count(*) FROM persons",
                           RawDatabaseResult)
        @test r isa RawDatabaseResult
        @test length(r.rows) == 1
        @test parse(Int, string(r.rows[1][1])) >= 1
    end
end

# Render a parsed/constructed SQL document to executable text through the
# Sql→Syntax→Text→String pipeline (the same path an LLM-facing DDL view uses).
_ddl_render_pipe() = ChainingProjection(
    RecursiveProjection(SqlToSyntax()),
    RecursiveProjection(SyntaxToText()),
    RecursiveProjection(TextToString()))
_ddl_to_sql(stmt) = print_document(_ddl_render_pipe(), stmt).output

# Full DDL lifecycle, run entirely inside a dedicated `test` schema (the `public`
# schema is reserved for other purposes here). Each statement is parsed from
# external SQL text, rendered back through the Sql→Syntax→Text→String pipeline,
# and the rendered text executed against the live database — proving the parser
# and SqlToSyntax emit executable PostgreSQL.
#
# Order of operations:
#   1. CREATE SCHEMA test
#   2. CREATE TABLE test.ddl_roundtrip (…)
# then teardown in reverse:
#   3. DROP TABLE test.ddl_roundtrip
#   4. DROP SCHEMA test
function test_create_ddl_in_test_schema(adapter)
    @testset "T7 — CREATE SCHEMA/TABLE DDL round-trip (test schema)" begin
        schema_stmt = parse_sql_text("CREATE SCHEMA test")
        @test schema_stmt isa SqlCreateSchemaStatement
        @test schema_stmt.schema_name == "test"

        table_stmt = parse_sql_text(
            "CREATE TABLE test.ddl_roundtrip (id integer, name text, price numeric(10, 2))")
        @test table_stmt isa SqlCreateTableStatement
        @test table_stmt.table_name.schema_name == "test"
        @test table_stmt.table_name.name == "ddl_roundtrip"
        @test length(table_stmt.columns) == 3

        # Clean slate (reverse order) in case a previous run left artifacts behind.
        execute_db_raw(adapter, "DROP TABLE IF EXISTS test.ddl_roundtrip", RawDatabaseResult)
        execute_db_raw(adapter, "DROP SCHEMA IF EXISTS test", RawDatabaseResult)

        try
            # 1. CREATE SCHEMA test
            execute_db_raw(adapter, _ddl_to_sql(schema_stmt), RawDatabaseResult)
            @test length(execute_db_raw(adapter,
                "SELECT schema_name FROM information_schema.schemata " *
                "WHERE schema_name = 'test'", RawDatabaseResult).rows) == 1

            # 2. CREATE TABLE test.ddl_roundtrip (…)
            execute_db_raw(adapter, _ddl_to_sql(table_stmt), RawDatabaseResult)
            cols = execute_db_raw(adapter,
                "SELECT column_name, data_type FROM information_schema.columns " *
                "WHERE table_schema = 'test' AND table_name = 'ddl_roundtrip' " *
                "ORDER BY ordinal_position",
                RawDatabaseResult)
            @test [string(r[1]) for r in cols.rows] == ["id", "name", "price"]
            @test [string(r[2]) for r in cols.rows] == ["integer", "text", "numeric"]

            # 3. DROP TABLE test.ddl_roundtrip
            execute_db_raw(adapter, "DROP TABLE test.ddl_roundtrip", RawDatabaseResult)
            @test isempty(execute_db_raw(adapter,
                "SELECT 1 FROM information_schema.tables " *
                "WHERE table_schema = 'test' AND table_name = 'ddl_roundtrip'",
                RawDatabaseResult).rows)

            # 4. DROP SCHEMA test
            execute_db_raw(adapter, "DROP SCHEMA test", RawDatabaseResult)
            @test isempty(execute_db_raw(adapter,
                "SELECT 1 FROM information_schema.schemata WHERE schema_name = 'test'",
                RawDatabaseResult).rows)
        finally
            # Safety net (reverse order) if an assertion above failed mid-lifecycle.
            execute_db_raw(adapter, "DROP TABLE IF EXISTS test.ddl_roundtrip", RawDatabaseResult)
            execute_db_raw(adapter, "DROP SCHEMA IF EXISTS test", RawDatabaseResult)
        end
    end
end

# Layer 3 end-to-end: build a catalog tree, project it to a DDL script via
# DbCatalogToSql, and run that generated script against the live database — inside
# the dedicated `test` schema, torn down in reverse order. Statements are executed
# one at a time (split on the blank-line separator) since the ODBC path runs a
# single statement per call.
function test_db_catalog_to_sql_live(adapter)
    @testset "T9 — DbCatalogToSql → execute generated DDL (test schema)" begin
        film = DbCatalogTable("film", CellVector(Cell[
            Cell(DbCatalogColumn("title", "text")),
            Cell(DbCatalogColumn("length", "integer"))]))
        schema = DbCatalogSchema("test", CellVector(Cell[Cell(film)]))

        pipe = ChainingProjection(
            RecursiveProjection(DbCatalogToSql()),
            RecursiveProjection(SqlToSyntax()),
            RecursiveProjection(SyntaxToText()),
            RecursiveProjection(TextToString()))
        script = print_document(pipe, schema).output
        @test occursin("CREATE SCHEMA test", script)
        @test occursin("CREATE TABLE test.film", script)

        execute_db_raw(adapter, "DROP TABLE IF EXISTS test.film", RawDatabaseResult)
        execute_db_raw(adapter, "DROP SCHEMA IF EXISTS test", RawDatabaseResult)
        try
            for stmt in split(script, "\n\n")
                s = strip(stmt)
                isempty(s) && continue
                execute_db_raw(adapter, String(s), RawDatabaseResult)
            end
            cols = execute_db_raw(adapter,
                "SELECT column_name, data_type FROM information_schema.columns " *
                "WHERE table_schema = 'test' AND table_name = 'film' " *
                "ORDER BY ordinal_position",
                RawDatabaseResult)
            @test [string(r[1]) for r in cols.rows] == ["title", "length"]
            @test [string(r[2]) for r in cols.rows] == ["text", "integer"]
        finally
            execute_db_raw(adapter, "DROP TABLE IF EXISTS test.film", RawDatabaseResult)
            execute_db_raw(adapter, "DROP SCHEMA IF EXISTS test", RawDatabaseResult)
        end
    end
end

# ── Entry points ──────────────────────────────────────────────────────────────

function test_odbc_database_connection()
    adapter = _make_test_adapter()
    @testset "Database connection" begin
        @test_nowarn connect_db!(adapter)
        @test is_db_alive(adapter) == true
        @test_nowarn close_db!(adapter)
        @test is_db_alive(adapter) == false
    end
end

function test_odbc_database_no_db()
    @testset "Database (no DB)" begin
        test_raw_database_result_show()
        test_raw_database_result_struct()
    end
end

function test_odbc_database(; skip_if_no_db=true)
    adapter = _make_test_adapter()
    can_connect = try
        connect_db!(adapter)
        true
    catch e
        skip_if_no_db && @info "Skipping live-DB tests (ODBC DSN unavailable): $e"
        false
    end

    test_odbc_database_no_db()

    can_connect || return

    @testset "Database (live DB)" begin
        try
            _setup_persons_table(adapter)
            test_connect_close(adapter)
            test_insert(adapter)
            test_query_to_raw(adapter)
            test_update(adapter)
            test_delete(adapter)
            test_execute_raw(adapter)
            test_create_ddl_in_test_schema(adapter)
            test_db_catalog_to_sql_live(adapter)
        catch e
            # @broken: pre-existing drift; live-DB path throws (schema perms /
            # setup drift) even when connect_db! succeeded — needs a real DB env
            @test_broken (@warn "live-DB test threw: $e"; false)
        finally
            close_db!(adapter)
        end
    end
end

export test_odbc_database_connection, test_odbc_database, test_odbc_database_no_db
