using System;
using System.Collections.Generic;
using Microsoft.EntityFrameworkCore;
using StationOp.API.Models;

namespace StationOp.API.Data;

public partial class StationOpDbContext : DbContext
{
    public StationOpDbContext()
    {
    }

    public StationOpDbContext(DbContextOptions<StationOpDbContext> options)
        : base(options)
    {
    }

    public virtual DbSet<BacklogTask> BacklogTasks { get; set; }

    public virtual DbSet<Device> Devices { get; set; }

    public virtual DbSet<DeviceCategory> DeviceCategories { get; set; }

    public virtual DbSet<MaintenanceLog> MaintenanceLogs { get; set; }

    public virtual DbSet<PowerReport> PowerReports { get; set; }

    public virtual DbSet<Station> Stations { get; set; }

    public virtual DbSet<User> Users { get; set; }

    public virtual DbSet<Carrier> Carriers { get; set; }

    public virtual DbSet<DevicePartner> DevicePartners { get; set; }

    public virtual DbSet<CompanyEquipment> CompanyEquipment { get; set; }
    public virtual DbSet<StoredFile> StoredFiles { get; set; }

    protected override void OnConfiguring(DbContextOptionsBuilder optionsBuilder)
    {
        if (!optionsBuilder.IsConfigured)
        {
            optionsBuilder.UseSqlServer("Name=DefaultConnection");
        }
    }

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<BacklogTask>(entity =>
        {
            entity.HasKey(e => e.TaskId).HasName("PK__BACKLOG___7C6949D18CC7E30F");

            entity.ToTable("BACKLOG_TASKS");

            entity.Property(e => e.TaskId).HasColumnName("TaskID");
            entity.Property(e => e.CompletedAt).HasColumnType("datetime");
            entity.Property(e => e.CreatedAt)
                .HasDefaultValueSql("(getdate())")
                .HasColumnType("datetime");
            entity.Property(e => e.DeviceId).HasColumnName("DeviceID");
            entity.Property(e => e.Location).HasMaxLength(250);
            entity.Property(e => e.Reason).HasMaxLength(500);
            entity.Property(e => e.Status)
                .HasMaxLength(50)
                .HasDefaultValue("Chờ xử lý");
            entity.Property(e => e.TaskType)
                .HasMaxLength(30)
                .HasDefaultValue("Phát sinh");
            entity.Property(e => e.TaskSubtype).HasMaxLength(80);
            entity.Property(e => e.AcceptedUserIds).HasMaxLength(1000);
            entity.Property(e => e.DueAt).HasColumnType("datetime2");
            entity.Property(e => e.AssignedUserIds).HasMaxLength(1000);
            entity.Property(e => e.ReportNote).HasMaxLength(1000);
            entity.Property(e => e.ConsumablesNote).HasMaxLength(1000);
            entity.HasOne(e => e.Equipment).WithMany()
                .HasForeignKey(e => e.EquipmentId)
                .OnDelete(DeleteBehavior.SetNull);

            entity.HasOne(d => d.Device).WithMany(p => p.BacklogTasks)
                .HasForeignKey(d => d.DeviceId)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_Backlog_Device");
        });

        modelBuilder.Entity<Device>(entity =>
        {
            entity.HasKey(e => e.DeviceId).HasName("PK__DEVICES__49E123318867795B");

            entity.ToTable("DEVICES");

            entity.Property(e => e.DeviceId).HasColumnName("DeviceID");
            entity.Property(e => e.CategoryId).HasColumnName("CategoryID");
            entity.Property(e => e.DeviceName).HasMaxLength(100);
            entity.Property(e => e.MaxIndex).HasDefaultValue(99999);
            entity.Property(e => e.SerialNumber)
                .HasMaxLength(50)
                .IsUnicode(false);
            entity.Property(e => e.StationId).HasColumnName("StationID");
            entity.Property(e => e.Status)
                .HasMaxLength(50)
                .IsUnicode(false)
                .HasDefaultValue("Hoạt động tốt");

            entity.HasOne(d => d.Category).WithMany(p => p.Devices)
                .HasForeignKey(d => d.CategoryId)
                .HasConstraintName("FK_DEVICES_DEVICE_CATEGORIES");
            entity.HasOne(d => d.SourceEquipment).WithMany()
                .HasForeignKey(d => d.SourceEquipmentId)
                .OnDelete(DeleteBehavior.SetNull);
        });

        modelBuilder.Entity<DeviceCategory>(entity =>
        {
            entity.HasKey(e => e.CategoryId).HasName("PK__DEVICE_C__19093A2BB7CB93B5");

            entity.ToTable("DEVICE_CATEGORIES");

            entity.Property(e => e.CategoryId).HasColumnName("CategoryID");
            entity.Property(e => e.CategoryName).HasMaxLength(100);
        });

        modelBuilder.Entity<MaintenanceLog>(entity =>
        {
            entity.HasKey(e => e.LogId).HasName("PK__MAINTENA__5E5499A8F55E540E");

            entity.ToTable("MAINTENANCE_LOGS");

            entity.Property(e => e.LogId).HasColumnName("LogID");
            entity.Property(e => e.ActionType).HasMaxLength(50);
            entity.Property(e => e.DeviceId).HasColumnName("DeviceID");
            entity.Property(e => e.ImagePathAfter)
                .HasMaxLength(255)
                .IsUnicode(false)
                .HasColumnName("ImagePath_After");
            entity.Property(e => e.ImagePathBefore)
                .HasMaxLength(255)
                .IsUnicode(false)
                .HasColumnName("ImagePath_Before");
            entity.Property(e => e.UpdatedAt)
                .HasDefaultValueSql("(getdate())")
                .HasColumnType("datetime");

            entity.HasOne(d => d.CreatedByNavigation).WithMany(p => p.MaintenanceLogs)
                .HasForeignKey(d => d.CreatedBy)
                .HasConstraintName("FK_MaintenanceLogs_User");

            entity.HasOne(d => d.Device).WithMany(p => p.MaintenanceLogs)
                .HasForeignKey(d => d.DeviceId)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK__MAINTENAN__Devic__5629CD9C");
        });

        modelBuilder.Entity<PowerReport>(entity =>
        {
            entity.HasKey(e => e.ReportId).HasName("PK__POWER_RE__D5BD48E509C5BADA");

            entity.ToTable("POWER_REPORTS");

            entity.Property(e => e.ReportId).HasColumnName("ReportID");
            entity.Property(e => e.ImagePathMeter)
                .HasMaxLength(255)
                .IsUnicode(false)
                .HasColumnName("ImagePath_Meter");
            entity.Property(e => e.ReportDate)
                .HasDefaultValueSql("(getdate())")
                .HasColumnType("datetime");
            entity.Property(e => e.StationId).HasColumnName("StationID");

            entity.HasOne(d => d.CreatedByNavigation).WithMany(p => p.PowerReports)
                .HasForeignKey(d => d.CreatedBy)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_PowerReports_User");

            entity.HasOne(d => d.Device).WithMany(p => p.PowerReports)
                .HasForeignKey(d => d.DeviceId)
                .IsRequired()
                .HasConstraintName("FK__POWER_REP__Devic__2A164134");
        
            entity.Property(e => e.ConfirmStatus).HasMaxLength(20).HasDefaultValue("Đã xác nhận");
            entity.HasOne(e => e.Task).WithMany()
                .HasForeignKey(e => e.TaskId)
                .OnDelete(DeleteBehavior.Restrict)
                .HasConstraintName("FK_PowerReports_Task");
        });

        modelBuilder.Entity<Station>(entity =>
        {
            entity.HasKey(e => e.StationId).HasName("PK__STATIONS__E0D8A6DDA755F85B");

            entity.ToTable("STATIONS");

            entity.HasIndex(e => e.StationCode, "UQ_STATIONS_StationCode").IsUnique();

            entity.Property(e => e.StationId).HasColumnName("StationID");
            entity.Property(e => e.Address).HasMaxLength(250);
            entity.Property(e => e.CreatedAt)
                .HasDefaultValueSql("(getdate())")
                .HasColumnType("datetime");
            entity.Property(e => e.GpsCoordinates)
                .HasMaxLength(50)
                .IsUnicode(false)
                .HasColumnName("GPS_Coordinates");
            entity.Property(e => e.StationCode).HasMaxLength(20);
            entity.Property(e => e.StationName).HasMaxLength(150);
            entity.Property(e => e.WardCode).HasMaxLength(10);
            entity.Property(e => e.WardName).HasMaxLength(100);
        });

        modelBuilder.Entity<User>(entity =>
        {
            entity.HasKey(e => e.UserId).HasName("PK__USERS__1788CCAC7C31D889");

            entity.ToTable("USERS");

            entity.Property(e => e.UserId).HasColumnName("UserID");
            entity.Property(e => e.AvatarPath)
                .HasMaxLength(255)
                .IsUnicode(false);
            entity.Property(e => e.CreatedAt)
                .HasDefaultValueSql("(getdate())")
                .HasColumnType("datetime");
            entity.Property(e => e.Email).HasMaxLength(255);
            entity.Property(e => e.FullName).HasMaxLength(100);
            entity.Property(e => e.Gender)
                .HasMaxLength(10)
                .IsUnicode(false);
            entity.Property(e => e.PasswordHash).HasMaxLength(255);
            entity.Property(e => e.PasswordResetTokenHash)
                .HasMaxLength(64)
                .IsUnicode(false)
                .IsConcurrencyToken();
            entity.Property(e => e.PasswordResetTokenExpiresAt).HasColumnType("datetime2");
            entity.Property(e => e.PhoneNumber)
                .HasMaxLength(15)
                .IsUnicode(false);
            entity.Property(e => e.Role).HasMaxLength(20);
            entity.Property(e => e.UpdatedAt).HasColumnType("datetime");
            entity.Property(e => e.Username).HasMaxLength(50);

            entity.HasIndex(e => e.Email)
                .HasDatabaseName("UX_USERS_Email")
                .IsUnique()
                .HasFilter("[Email] IS NOT NULL");
            entity.HasIndex(e => e.PasswordResetTokenHash)
                .HasDatabaseName("UX_USERS_PasswordResetTokenHash")
                .IsUnique()
                .HasFilter("[PasswordResetTokenHash] IS NOT NULL");
        });

        modelBuilder.Entity<Carrier>(entity =>
        {
            entity.ToTable("CARRIERS");
            entity.HasKey(e => e.CarrierId);
            entity.Property(e => e.CarrierName).HasMaxLength(50).IsRequired();
            entity.Property(e => e.Note).HasMaxLength(2000);
        });

        modelBuilder.Entity<StoredFile>(entity =>
        {
            entity.ToTable("STORED_FILES");
            entity.HasKey(e => e.StoredFileId);
            entity.Property(e => e.CreatedAt).HasColumnType("datetime").HasDefaultValueSql("(getdate())");
            entity.HasIndex(e => new { e.EntityType, e.EntityId, e.CreatedAt });
        });

        modelBuilder.Entity<DevicePartner>(entity =>
        {
            entity.ToTable("DEVICE_PARTNERS");
            entity.HasKey(e => e.DevicePartnerId);
            entity.Property(e => e.CarrierStationCode).HasMaxLength(50).IsRequired();
            entity.Property(e => e.Note).HasMaxLength(500);
            entity.Property(e => e.CreatedAt).HasColumnType("datetime");
            entity.HasIndex(e => e.DeviceId).IsUnique();
            entity.HasOne(e => e.Station).WithMany()
                .HasForeignKey(e => e.StationId)
                .OnDelete(DeleteBehavior.Restrict)
                .HasConstraintName("FK_DevicePartners_Station");
            entity.HasOne(e => e.Carrier).WithMany(c => c.DevicePartners)
                .HasForeignKey(e => e.CarrierId)
                .OnDelete(DeleteBehavior.Restrict)
                .HasConstraintName("FK_DevicePartners_Carrier");
            entity.HasOne(e => e.Device).WithOne(d => d.Partner)
                .HasForeignKey<DevicePartner>(e => e.DeviceId)
                .OnDelete(DeleteBehavior.Cascade)
                .HasConstraintName("FK_DevicePartners_Device");
        });
         
        modelBuilder.Entity<CompanyEquipment>(entity =>
        {
            entity.ToTable("COMPANY_EQUIPMENT");
            entity.HasKey(e => e.EquipmentId);
            entity.Property(e => e.EquipmentName).HasMaxLength(200).IsRequired();
            entity.Property(e => e.EquipmentCode).HasMaxLength(100);
            entity.Property(e => e.Unit).HasMaxLength(50);
            entity.Property(e => e.Note).HasMaxLength(2000);
            entity.Property(e => e.CreatedAt).HasColumnType("datetime");
            entity.HasOne(e => e.Category).WithMany()
                .HasForeignKey(e => e.CategoryId)
                .OnDelete(DeleteBehavior.SetNull);
        });

        OnModelCreatingPartial(modelBuilder);
    }

    partial void OnModelCreatingPartial(ModelBuilder modelBuilder);
}
