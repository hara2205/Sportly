using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Sportly.Services.Migrations
{
    /// <inheritdoc />
    public partial class SandboxReconciliation : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTime>(
                name: "NextCheckUtc",
                table: "Refund",
                type: "datetime2",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "NextCheckUtc",
                table: "Payment",
                type: "datetime2",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "RequestKey",
                table: "Payment",
                type: "uniqueidentifier",
                nullable: false,
                defaultValueSql: "NEWID()");

            migrationBuilder.CreateIndex(
                name: "IX_Refund_NextCheckUtc",
                table: "Refund",
                column: "NextCheckUtc");

            migrationBuilder.CreateIndex(
                name: "IX_Payment_NextCheckUtc",
                table: "Payment",
                column: "NextCheckUtc");

            migrationBuilder.CreateIndex(
                name: "IX_Payment_RequestKey",
                table: "Payment",
                column: "RequestKey",
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_Refund_NextCheckUtc",
                table: "Refund");

            migrationBuilder.DropIndex(
                name: "IX_Payment_NextCheckUtc",
                table: "Payment");

            migrationBuilder.DropIndex(
                name: "IX_Payment_RequestKey",
                table: "Payment");

            migrationBuilder.DropColumn(
                name: "NextCheckUtc",
                table: "Refund");

            migrationBuilder.DropColumn(
                name: "NextCheckUtc",
                table: "Payment");

            migrationBuilder.DropColumn(
                name: "RequestKey",
                table: "Payment");
        }
    }
}
