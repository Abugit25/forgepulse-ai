using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.DependencyInjection;
using Npgsql;
using System.Net.Http.Json;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddCors(o => o.AddDefaultPolicy(p => p.AllowAnyOrigin().AllowAnyHeader().AllowAnyMethod()));
builder.Services.AddHttpClient();

var app = builder.Build();
app.UseCors();

string connStr = Environment.GetEnvironmentVariable("DB_CONN") 
    ?? "Host=localhost;Database=forgepulse;Username=postgres;Password=postgres";
string aiUrl = Environment.GetEnvironmentVariable("AI_URL") ?? "http://localhost:8000";

app.MapGet("/api/assets", async () =>
{
    var list = new List<object>();
    await using var conn = new NpgsqlConnection(connStr);
    await conn.OpenAsync();
    await using var cmd = new NpgsqlCommand("SELECT id, asset_code, name, sector, plant_location, status, risk_score FROM assets ORDER BY risk_score DESC", conn);
    await using var reader = await cmd.ExecuteReaderAsync();
    while (await reader.ReadAsync())
    {
        list.Add(new {
            id = reader.GetGuid(0),
            assetCode = reader.GetString(1),
            name = reader.GetString(2),
            sector = reader.GetString(3),
            plantLocation = reader.GetString(4),
            status = reader.GetString(5),
            riskScore = reader.GetInt32(6)
        });
    }
    return Results.Ok(list);
});

app.MapGet("/api/dashboard-summary", async () =>
{
    var alerts = new List<object>();
    await using var conn = new NpgsqlConnection(connStr);
    await conn.OpenAsync();
    const string sql = @"
        SELECT a.id, s.asset_code, s.name, s.sector, a.severity, a.summary, a.root_cause, a.recommended_action, a.citation, a.confidence_score, a.acknowledged
        FROM ai_alerts a JOIN assets s ON a.asset_id = s.id ORDER BY a.created_at DESC";
    await using var cmd = new NpgsqlCommand(sql, conn);
    await using var reader = await cmd.ExecuteReaderAsync();
    while (await reader.ReadAsync())
    {
        alerts.Add(new {
            id = reader.GetGuid(0),
            assetCode = reader.GetString(1),
            assetName = reader.GetString(2),
            sector = reader.GetString(3),
            severity = reader.GetString(4),
            summary = reader.GetString(5),
            rootCause = reader.GetString(6),
            recommendedAction = reader.GetString(7),
            citation = reader.GetString(8),
            confidence = reader.GetDouble(9),
            acknowledged = reader.GetBoolean(10)
        });
    }
    return Results.Ok(alerts);
});

app.MapPost("/api/assets/{assetCode}/diagnose", async (string assetCode, IHttpClientFactory httpFactory) =>
{
    await using var conn = new NpgsqlConnection(connStr);
    await conn.OpenAsync();

    await using var sopCmd = new NpgsqlCommand("SELECT doc_title || ' (' || section_ref || ')', content FROM maintenance_sops WHERE asset_code = @code LIMIT 1", conn);
    sopCmd.Parameters.AddWithValue("code", assetCode);
    string sopRef = "Standard Plant SOP", sopText = "Inspect asset telemetry thresholds.";
    await using (var r = await sopCmd.ExecuteReaderAsync())
    {
        if (await r.ReadAsync()) { sopRef = r.GetString(0); sopText = r.GetString(1); }
    }

    var telemetry = new List<object>();
    string sector = "Oil & Gas";
    await using var telCmd = new NpgsqlCommand(@"
        SELECT s.sector, t.temperature_c, t.vibration_mm_s, t.pressure_bar, t.cycle_time_sec 
        FROM telemetry_readings t JOIN assets s ON t.asset_id = s.id 
        WHERE s.asset_code = @code ORDER BY t.recorded_at ASC", conn);
    telCmd.Parameters.AddWithValue("code", assetCode);
    await using (var r = await telCmd.ExecuteReaderAsync())
    {
        while (await r.ReadAsync())
        {
            sector = r.GetString(0);
            telemetry.Add(new {
                temperature_c = r.GetDouble(1),
                vibration_mm_s = r.GetDouble(2),
                pressure_bar = r.GetDouble(3),
                cycle_time_sec = r.IsDBNull(4) ? (double?)null : r.GetDouble(4)
            });
        }
    }

    var client = httpFactory.CreateClient();
    var response = await client.PostAsJsonAsync($"{aiUrl}/analyze", new {
        asset_code = assetCode,
        sector = sector,
        telemetry = telemetry,
        sop_reference = sopRef,
        sop_text = sopText
    });

    var aiResult = await response.Content.ReadFromJsonAsync<object>();
    return Results.Ok(aiResult);
});

app.MapPost("/api/alerts/{id}/acknowledge", async (Guid id) =>
{
    await using var conn = new NpgsqlConnection(connStr);
    await conn.OpenAsync();
    await using var cmd = new NpgsqlCommand("UPDATE ai_alerts SET acknowledged = TRUE WHERE id = @id", conn);
    cmd.Parameters.AddWithValue("id", id);
    await cmd.ExecuteNonQueryAsync();
    return Results.Ok(new { status = "Acknowledged by Engineer" });
});

app.Run();