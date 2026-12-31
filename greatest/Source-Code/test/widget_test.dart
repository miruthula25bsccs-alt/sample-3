import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/app.dart';
import 'package:rainwater_calculator/models/auth_models.dart';
import 'package:rainwater_calculator/models/project_models.dart';
import 'package:rainwater_calculator/providers/auth_controller.dart';
import 'package:rainwater_calculator/providers/project_controller.dart';
import 'package:rainwater_calculator/services/auth_service.dart';
import 'package:rainwater_calculator/services/session_manager.dart';
import 'package:rainwater_calculator/utils/credential_hasher.dart';
import 'package:rainwater_calculator/utils/csv_exporter.dart';
import 'package:rainwater_calculator/utils/dependency_manager.dart';
import 'package:rainwater_calculator/utils/progress_analyzer.dart';
import 'package:rainwater_calculator/utils/quote_analyzer.dart';
import 'package:rainwater_calculator/utils/quote_comparator.dart';
import 'package:rainwater_calculator/utils/schedule_analyzer.dart';
import 'package:rainwater_calculator/utils/validators.dart';
import 'package:rainwater_calculator/widgets/auth_guard.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CredentialHasher', () {
    test('matches standard SHA-256 test vectors', () {
      expect(
        CredentialHasher.sha256Hex(''),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        CredentialHasher.sha256Hex('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(
        CredentialHasher.sha256Hex(
          'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq',
        ),
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
      );
    });

    test('salted hash round-trip verifies matching password and rejects wrong one', () {
      final record = CredentialHasher.hashPassword(
        'password123',
        iterations: 16,
      );
      expect(record.startsWith(r'sha256$16$'), isTrue);
      expect(record.contains('password123'), isFalse);
      expect(CredentialHasher.verifyPassword('password123', record), isTrue);
      expect(CredentialHasher.verifyPassword('password124', record), isFalse);
      expect(CredentialHasher.constantTimeEquals('abc', 'abc'), isTrue);
      expect(CredentialHasher.constantTimeEquals('abc', 'abd'), isFalse);
      expect(CredentialHasher.constantTimeEquals('abc', 'ab'), isFalse);
    });
  });

  group('Validators', () {
    test('enforces username and password rules', () {
      expect(Validators.username(''), 'Please enter your username');
      expect(Validators.username('ab'), 'Username must be at least 3 characters');
      expect(Validators.username('user name'), 'Username cannot contain spaces');
      expect(
        Validators.username('user@name'),
        'Username can only use letters, numbers, dots, underscores, or hyphens',
      );
      expect(Validators.username('admin'), isNull);

      expect(Validators.password(''), 'Please enter your password');
      expect(Validators.password('123'), 'Password must be at least 6 characters');
      expect(Validators.password('password123'), isNull);

      final invalid = Validators.validateLoginForm(username: 'a', password: '1');
      expect(invalid.isValid, isFalse);
      expect(invalid.usernameError, isNotNull);
      expect(invalid.passwordError, isNotNull);
    });
  });

  group('ProjectController', () {
    test('computes consistent budget, expenses, and progress summaries', () {
      final controller = ProjectController();
      final summary = controller.summary;

      expect(summary.totalBudget, 50000);
      expect(summary.paidExpenses, 28600);
      expect(summary.pendingExpenses, 6100);
      expect(summary.overdueExpenses, 1400);
      expect(summary.totalExpenses, 36100);
      expect(summary.remainingBudget, 13900);
      expect(summary.totalRooms, 5);
      expect(summary.totalJobs, 7);

      final roomSpentTotal = controller.rooms.fold<double>(
        0,
        (sum, room) => sum + room.spentAmount,
      );
      expect(roomSpentTotal, summary.totalExpenses);

      final beforeProgress = summary.overallProgress;
      controller.toggleJobCompletion('j1');
      expect(controller.summary.overallProgress, greaterThan(beforeProgress));

      final beforeBought = controller.summary.purchasedShoppingCount;
      controller.toggleShoppingItem('s2');
      expect(controller.summary.purchasedShoppingCount, beforeBought + 1);

      controller.setCurrency(AppCurrency.inr);
      expect(controller.formatMoney(50000), '₹50,000');
      controller.dispose();
    });

    test('supports full project CRUD with persistence and validation', () async {
      final controller = ProjectController();
      expect(controller.projects.length, 2);

      // Validators.
      expect(Validators.projectName(''), isNotNull);
      expect(Validators.projectBudget('0'), isNotNull);
      expect(
        Validators.dateRange(
          startDate: DateTime(2027, 2, 10),
          endDate: DateTime(2027, 2, 1),
        ),
        isNotNull,
      );

      // Create.
      final created = await controller.createProject(
        name: 'Solar Pump Shed',
        description: 'Build sheltered pump housing with rainwater feed.',
        location: 'Mysuru, KA',
        budget: 18500,
        startDate: DateTime(2027, 3, 1),
        endDate: DateTime(2027, 4, 15),
        status: ProjectStatus.planning,
        setAsActive: true,
      );
      expect(controller.projects.length, 3);
      expect(controller.activeProjectId, created.id);
      expect(controller.summary.totalBudget, 18500);

      // Restore in a fresh controller to verify SharedPreferences persistence.
      final restored = ProjectController();
      await restored.loadProjects();
      expect(restored.projects.length, 3);
      expect(restored.activeProject?.name, 'Solar Pump Shed');

      // Update.
      final updated = await restored.updateProject(
        created.copyWith(
          name: 'Solar Pump Station',
          budget: 21000,
          status: ProjectStatus.inProgress,
        ),
      );
      expect(updated?.name, 'Solar Pump Station');
      expect(updated?.budget, 21000);
      expect(updated?.status, ProjectStatus.inProgress);

      // Delete.
      final deleted = await restored.deleteProject(created.id);
      expect(deleted, isTrue);
      expect(restored.projects.length, 2);
      expect(restored.activeProjectId, isNot(created.id));

      controller.dispose();
      restored.dispose();
    });

    test('serializes full workspace snapshot, persists mutations, migrates legacy keys, and validates backup imports', () async {
      final controller = ProjectController();
      controller.toggleJobCompletion('j1');
      controller.toggleShoppingItem('s2');
      controller.updateQuotationStatus('q2', QuotationStatus.approved);
      controller.setCurrency(AppCurrency.eur);
      controller.setThemeMode(ThemeMode.dark);
      await controller.retrySave();

      // Export & round-trip via a fresh controller.
      final exported = controller.exportBackupJson();
      final decoded = jsonDecode(exported) as Map<String, dynamic>;
      expect(decoded['schemaVersion'], ProjectWorkspaceSnapshot.currentSchemaVersion);
      expect((decoded['rooms'] as List).length, 5);
      expect((decoded['jobs'] as List).length, 7);
      expect((decoded['milestones'] as List).length, 5);
      expect((decoded['quotations'] as List).length, 4);
      expect((decoded['payments'] as List).length, 7);
      expect((decoded['shoppingItems'] as List).length, 6);

      final restored = ProjectController();
      await restored.initialize();
      expect(restored.currency, AppCurrency.eur);
      expect(restored.themeMode, ThemeMode.dark);
      expect(restored.jobs.firstWhere((j) => j.id == 'j1').status, JobStatus.done);
      expect(restored.shoppingItems.firstWhere((s) => s.id == 's2').isPurchased, isTrue);
      expect(
        restored.quotations.firstWhere((q) => q.id == 'q2').status,
        QuotationStatus.approved,
      );
      expect(restored.pendingChangesCount, greaterThan(0));

      // Invalid import must fail without losing existing user data.
      final badImport = await restored.importBackupJson('{not valid json');
      expect(badImport.isSuccess, isFalse);
      expect(restored.currency, AppCurrency.eur);

      // Valid import restores snapshot cleanly.
      final goodImport = await restored.importBackupJson(exported);
      expect(goodImport.isSuccess, isTrue);

      // Legacy migration preserves existing prompt-4 user projects.
      SharedPreferences.setMockInitialValues({
        'managed_projects_v1': jsonEncode([
          ProjectItem(
            id: 'legacy_1',
            name: 'Legacy Rooftop Project',
            description: 'Migrated from older key.',
            location: 'Chennai, IN',
            budget: 33000,
            startDate: DateTime(2026, 10, 1),
            endDate: DateTime(2026, 12, 31),
            status: ProjectStatus.inProgress,
            createdAt: DateTime(2026, 10, 1),
            updatedAt: DateTime(2026, 10, 2),
          ).toJson(),
        ]),
        'managed_active_project_id_v1': 'legacy_1',
      });

      final migrated = ProjectController();
      await migrated.initialize();
      expect(migrated.projects.length, 1);
      expect(migrated.activeProject?.name, 'Legacy Rooftop Project');
      expect(migrated.summary.totalBudget, 33000);

      controller.dispose();
      restored.dispose();
      migrated.dispose();
    });

    test('supports full room CRUD with rename syncing, validation, and persistence', () async {
      final controller = ProjectController();
      expect(controller.rooms.length, 5);

      // Room validators.
      expect(Validators.roomName(''), isNotNull);
      expect(Validators.roomBudget('0'), isNotNull);
      expect(Validators.roomArea('-5'), isNotNull);
      expect(Validators.roomArea(''), isNull);

      // Create.
      final created = await controller.createRoom(
        name: 'Guest Suite',
        category: 'Interior',
        description: 'Painting, warm lights, and low-flow faucet.',
        allocatedBudget: 7500,
        spentAmount: 1200,
        areaSqFt: 240,
        status: RoomStatus.inProgress,
        progress: 0.35,
        icon: Icons.bed_outlined,
      );
      expect(controller.rooms.length, 6);
      expect(created.description, 'Painting, warm lights, and low-flow faucet.');

      // Update + mark completed normalizes progress to 1.0.
      final updated = await controller.updateRoom(
        created.copyWith(
          name: 'Guest Bedroom',
          allocatedBudget: 8200,
          status: RoomStatus.completed,
        ),
      );
      expect(updated?.name, 'Guest Bedroom');
      expect(updated?.allocatedBudget, 8200);
      expect(updated?.progress, 1.0);

      // Renaming an existing room updates linked jobs.
      final renamed = await controller.updateRoom(
        controller.rooms.firstWhere((r) => r.id == 'r2').copyWith(
              name: 'Modern Kitchen',
            ),
      );
      expect(renamed?.name, 'Modern Kitchen');
      expect(controller.jobCountForRoom('Modern Kitchen'), greaterThan(0));

      // Persists across fresh controller instances.
      final reloaded = ProjectController();
      await reloaded.initialize();
      expect(reloaded.rooms.any((r) => r.name == 'Guest Bedroom'), isTrue);
      expect(reloaded.rooms.any((r) => r.name == 'Modern Kitchen'), isTrue);

      // Delete.
      final deleted = await reloaded.deleteRoom(created.id);
      expect(deleted, isTrue);
      expect(reloaded.rooms.length, 5);
      expect(reloaded.getRoomById(created.id), isNull);

      controller.dispose();
      reloaded.dispose();
    });

    test('supports full job CRUD with 5 statuses, legacy status migration, and persistence', () async {
      final controller = ProjectController();
      expect(controller.jobs.length, 7);

      // Legacy status migration (`pending` -> `planned`, `completed` -> `done`).
      expect(JobStatus.fromString('pending'), JobStatus.planned);
      expect(JobStatus.fromString('completed'), JobStatus.done);
      expect(JobStatus.fromString('quoted'), JobStatus.quoted);
      expect(JobStatus.fromString('blocked'), JobStatus.blocked);
      expect(JobStatus.fromString('inProgress'), JobStatus.inProgress);

      // Job validators.
      expect(Validators.jobName(''), isNotNull);
      expect(Validators.jobContractor(''), isNotNull);
      expect(Validators.jobBudget('0'), isNotNull);

      // Create job.
      final created = await controller.createJob(
        title: 'Install pressure booster pump',
        roomName: 'Roof & Harvest Tank',
        category: 'Plumbing',
        description: 'Add 0.5HP booster pump with auto pressure cutoff.',
        contractor: 'AquaFlow Crew',
        budget: 4200,
        actualCost: 500,
        startDate: DateTime(2027, 1, 10),
        deadline: DateTime(2027, 1, 18),
        status: JobStatus.planned,
        priority: JobPriority.high,
      );
      expect(controller.jobs.length, 8);
      expect(created.status, JobStatus.planned);

      // Cycle through Quoted -> In progress -> Blocked -> Done.
      final quoted = await controller.setJobStatus(created.id, JobStatus.quoted);
      expect(quoted?.status, JobStatus.quoted);
      final inProg =
          await controller.setJobStatus(created.id, JobStatus.inProgress);
      expect(inProg?.status, JobStatus.inProgress);
      final blocked =
          await controller.setJobStatus(created.id, JobStatus.blocked);
      expect(blocked?.status, JobStatus.blocked);
      final done = await controller.setJobStatus(created.id, JobStatus.done);
      expect(done?.status, JobStatus.done);
      expect(done?.isDone, isTrue);

      // Edit & persist across fresh controller.
      final updated = await controller.updateJob(
        done!.copyWith(
          title: 'Install smart booster pump',
          estimatedCost: 4600,
        ),
      );
      expect(updated?.title, 'Install smart booster pump');
      expect(updated?.estimatedCost, 4600);

      final reloaded = ProjectController();
      await reloaded.initialize();
      expect(
        reloaded.jobs.any((j) => j.title == 'Install smart booster pump'),
        isTrue,
      );

      // Delete.
      final deleted = await reloaded.deleteJob(created.id);
      expect(deleted, isTrue);
      expect(reloaded.jobs.length, 7);
      expect(reloaded.getJobById(created.id), isNull);

      controller.dispose();
      reloaded.dispose();
    });
  });

  group('ScheduleAnalyzer', () {
    test('detects overdue tasks, contractor/room overlaps, and ignores done jobs', () {
      final ref = DateTime(2027, 1, 10);
      final jobs = [
        JobItem(
          id: 't1',
          title: 'Overdue roof task',
          roomName: 'Roof',
          assignee: 'Arjun',
          priority: JobPriority.high,
          status: JobStatus.inProgress,
          dueDate: 'Jan 05',
          startDate: DateTime(2027, 1, 1),
          deadline: DateTime(2027, 1, 5),
          estimatedCost: 1000,
          actualCost: 0,
        ),
        JobItem(
          id: 't2',
          title: 'Overlapping contractor task',
          roomName: 'Garage',
          assignee: 'Arjun',
          priority: JobPriority.medium,
          status: JobStatus.planned,
          dueDate: 'Jan 12',
          startDate: DateTime(2027, 1, 4),
          deadline: DateTime(2027, 1, 12),
          estimatedCost: 800,
          actualCost: 0,
        ),
        JobItem(
          id: 't3',
          title: 'Completed roof task',
          roomName: 'Roof',
          assignee: 'Arjun',
          priority: JobPriority.low,
          status: JobStatus.done,
          dueDate: 'Jan 03',
          startDate: DateTime(2027, 1, 1),
          deadline: DateTime(2027, 1, 3),
          estimatedCost: 500,
          actualCost: 500,
        ),
      ];

      final report = ScheduleAnalyzer.analyze(jobs, referenceDate: ref);
      expect(report.overdueJobs.length, 1);
      expect(report.overdueJobs.first.id, 't1');
      expect(report.conflicts.length, 1);
      expect(report.conflicts.first.isContractorConflict, isTrue);
      expect(report.conflicts.first.overlapDays, 2);
      expect(report.conflictingJobIds, containsAll(['t1', 't2']));
      expect(report.conflictingJobIds.contains('t3'), isFalse);
      expect(report.totalDays, greaterThanOrEqualTo(7));
    });
  });

  group('DependencyManager & Undo History', () {
    test('prevents circular dependencies, auto-adjusts dates, persists history, and undoes', () async {
      final controller = ProjectController();

      // Seeded: j4 depends on j1 (j1 ends Jan 4, j4 starts Jan 2 -> overlapping initially).
      expect(controller.getJobById('j4')!.dependsOn, contains('j1'));

      // Self-dependency blocked.
      final self = await controller.addJobDependency('j1', 'j1');
      expect(self.isSuccess, isFalse);

      // Direct cycle blocked (j1 cannot depend on j4 since j4 depends on j1).
      final directCycle = await controller.addJobDependency('j1', 'j4');
      expect(directCycle.isSuccess, isFalse);
      expect(directCycle.errorMessage, contains('Circular dependency'));

      // Create chain: jA -> jB -> jC, then verify multi-hop cycle jA -> jC is blocked.
      final jA = await controller.createJob(
        title: 'Task A',
        roomName: 'Living Room',
        category: 'General',
        description: 'First',
        contractor: 'Crew A',
        budget: 500,
        startDate: DateTime(2027, 2, 1),
        deadline: DateTime(2027, 2, 5),
        status: JobStatus.planned,
      );
      final jB = await controller.createJob(
        title: 'Task B',
        roomName: 'Living Room',
        category: 'General',
        description: 'Second',
        contractor: 'Crew B',
        budget: 600,
        startDate: DateTime(2027, 2, 3), // overlaps A -> should auto-shift to Feb 6..Feb 8
        deadline: DateTime(2027, 2, 5),
        status: JobStatus.planned,
      );
      final jC = await controller.createJob(
        title: 'Task C',
        roomName: 'Living Room',
        category: 'General',
        description: 'Third',
        contractor: 'Crew C',
        budget: 700,
        startDate: DateTime(2027, 2, 4), // overlaps B -> should auto-shift after B
        deadline: DateTime(2027, 2, 6),
        status: JobStatus.planned,
      );

      final linkAB = await controller.addJobDependency(jB.id, jA.id);
      expect(linkAB.isSuccess, isTrue);
      expect(linkAB.adjustedCount, 1);
      expect(controller.getJobById(jB.id)!.startDate, DateTime(2027, 2, 6));
      expect(controller.getJobById(jB.id)!.deadline, DateTime(2027, 2, 8));

      final linkBC = await controller.addJobDependency(jC.id, jB.id);
      expect(linkBC.isSuccess, isTrue);
      expect(controller.getJobById(jC.id)!.startDate, DateTime(2027, 2, 9));
      expect(controller.getJobById(jC.id)!.deadline, DateTime(2027, 2, 11));

      // Transitive cycle blocked: jA cannot depend on jC.
      final multiHopCycle = await controller.addJobDependency(jA.id, jC.id);
      expect(multiHopCycle.isSuccess, isFalse);
      expect(multiHopCycle.errorMessage, contains('Circular dependency'));

      // Push jA later and confirm cascade reaches jB and jC.
      await controller.updateJob(
        controller.getJobById(jA.id)!.copyWith(
              startDate: DateTime(2027, 2, 5),
              deadline: DateTime(2027, 2, 10),
            ),
      );
      expect(controller.getJobById(jB.id)!.startDate, DateTime(2027, 2, 11));
      expect(controller.getJobById(jC.id)!.startDate, DateTime(2027, 2, 14));

      // Undo restores pre-cascade dates.
      final undoneText = await controller.undoLastScheduleChange();
      expect(undoneText, isNotNull);
      expect(controller.getJobById(jB.id)!.startDate, DateTime(2027, 2, 6));
      expect(controller.getJobById(jC.id)!.startDate, DateTime(2027, 2, 9));

      // History persists across fresh controllers.
      final reloaded = ProjectController();
      await reloaded.initialize();
      expect(reloaded.canUndoScheduleChange, isTrue);
      expect(reloaded.scheduleHistory.length, greaterThanOrEqualTo(2));

      // Deleting jA cleans dangling dependency link from jB.
      await reloaded.deleteJob(jA.id);
      expect(reloaded.getJobById(jB.id)!.dependsOn.contains(jA.id), isFalse);

      // Verify DependencyManager direct lookup helper.
      expect(
        DependencyManager.directDependentsOf(reloaded.jobs, jB.id)
            .any((j) => j.id == jC.id),
        isTrue,
      );

      controller.dispose();
      reloaded.dispose();
    });
  });

  group('CsvExporter', () {
    test('escapes RFC 4180 special chars and exports rooms, jobs, and timeline CSV', () {
      expect(CsvExporter.escapeCell('plain'), 'plain');
      expect(CsvExporter.escapeCell('a,b'), '"a,b"');
      expect(CsvExporter.escapeCell('say "hi"'), '"say ""hi"""');
      expect(CsvExporter.escapeCell('line1\nline2'), '"line1\nline2"');

      final controller = ProjectController();
      final roomsCsv = CsvExporter.exportRooms(controller.rooms);
      expect(roomsCsv.startsWith('ID,Name,Category,Description,AreaSqFt,Status,ProgressPct,Budget,Spent,Remaining'), isTrue);
      expect(roomsCsv.split('\n').length, controller.rooms.length + 1);
      expect(roomsCsv, contains('Living Room'));

      final jobsCsv = CsvExporter.exportJobs(controller.jobs);
      expect(jobsCsv.startsWith('ID,JobName,Room,Category,Description,Contractor,Priority,Status,StartDate,Deadline,Budget,ActualCost,DependsOn'), isTrue);
      expect(jobsCsv.split('\n').length, controller.jobs.length + 1);
      expect(jobsCsv, contains('Install gutter leaf guards'));

      final timelineCsv = CsvExporter.exportTimeline(
        jobs: controller.jobs,
        milestones: controller.milestones,
        referenceDate: DateTime(2027, 1, 10),
      );
      expect(timelineCsv.startsWith('RecordType,ID,Title,'), isTrue);
      expect(timelineCsv, contains('Task,'));
      expect(timelineCsv, contains('Milestone,'));
      expect(
        timelineCsv.split('\n').length,
        controller.jobs.length + controller.milestones.length + 1,
      );

      controller.dispose();
    });
  });

  group('Contractor Quotations', () {
    test('calculates totals, serializes JSON, supports CRUD and legacy snapshots', () async {
      final controller = ProjectController();
      expect(controller.quotations.length, 4);

      // Verify seeded quotation math matches grand total.
      expect(controller.getQuotationById('q1')!.grandTotal, 7200);
      expect(controller.getQuotationById('q2')!.grandTotal, 3450);
      expect(controller.getQuotationById('q3')!.grandTotal, 5100);
      expect(controller.getQuotationById('q4')!.grandTotal, 2800);

      // Validators.
      expect(Validators.quotationVendor(''), isNotNull);
      expect(Validators.quotationScope(''), isNotNull);
      expect(Validators.quotationEmail('bad-email'), isNotNull);
      expect(Validators.quotationEmail('ok@vendor.com'), isNull);
      expect(Validators.taxRate('150'), isNotNull);
      expect(Validators.taxRate('18'), isNull);

      // Create contractor quotation with full itemized breakdown.
      final created = await controller.createQuotation(
        reference: 'QT-2026-099',
        vendor: 'HydroTech Plumbing',
        contactPerson: 'Anil Kumar',
        phone: '+91 98450 11223',
        email: 'anil@hydrotech.example',
        address: 'MG Road, Bengaluru',
        scope: 'UV filtration and booster line setup',
        workScopeItems: const [
          QuotationLineItem(
            description: 'UV sterilization unit',
            quantity: 2,
            unit: 'pcs',
            unitPrice: 500,
          ),
        ],
        labourCost: 600,
        materialCost: 400,
        exclusions: const ['Electrical panel upgrade'],
        taxRatePercent: 10,
        additionalFees: 100,
        warranty: '3 years parts & labour',
        depositAmount: 500,
        validityDate: DateTime(2027, 3, 15),
        status: QuotationStatus.pending,
      );

      // (1000 + 600 + 400) = 2000 subtotal + 200 tax + 100 fees = 2300.
      expect(created.scopeItemsTotal, 1000);
      expect(created.subtotal, 2000);
      expect(created.taxAmount, 200);
      expect(created.grandTotal, 2300);
      expect(created.balanceAfterDeposit, 1800);

      // Persist & reload in a fresh controller.
      final reloaded = ProjectController();
      await reloaded.initialize();
      final fetched = reloaded.getQuotationById(created.id);
      expect(fetched, isNotNull);
      expect(fetched!.vendor, 'HydroTech Plumbing');
      expect(fetched.warranty, '3 years parts & labour');
      expect(fetched.exclusions, contains('Electrical panel upgrade'));
      expect(fetched.grandTotal, 2300);

      // Update.
      final updated = await reloaded.updateQuotation(
        fetched.copyWith(
          labourCost: 900,
          status: QuotationStatus.approved,
        ),
      );
      expect(updated?.status, QuotationStatus.approved);
      // (1000 + 900 + 400) = 2300 + 230 tax + 100 fees = 2630.
      expect(updated?.grandTotal, 2630);

      // Delete.
      final deleted = await reloaded.deleteQuotation(created.id);
      expect(deleted, isTrue);
      expect(reloaded.getQuotationById(created.id), isNull);

      // Legacy snapshot JSON without new fields still decodes cleanly.
      final legacy = QuotationItem.fromJson({
        'id': 'q_legacy',
        'reference': 'QT-OLD-001',
        'vendor': 'Legacy Vendor',
        'scope': 'Basic repair',
        'amount': 1250,
        'status': 'pending',
        'validUntil': 'Jan 30, 2027',
        'lineItems': ['Pipe repair — 1,250'],
      });
      expect(legacy, isNotNull);
      expect(legacy!.grandTotal, 1250);
      expect(legacy.workScopeItems, isEmpty);

      controller.dispose();
      reloaded.dispose();
    });
  });

  group('QuoteComparator', () {
    test('identifies lowest quote, spread, and positive/negative budget difference', () {
      final controller = ProjectController();
      final result = QuoteComparator.compare(
        quotes: controller.quotations,
        referenceBudget: 5000,
      );

      // Seeded totals: q1=7200, q2=3450, q3=5100, q4=2800.
      expect(result.lowestEntry?.quote.id, 'q4');
      expect(result.highestEntry?.quote.id, 'q1');
      expect(result.spread, 4400);

      final q4Entry = result.entries.firstWhere((e) => e.quote.id == 'q4');
      expect(q4Entry.isLowest, isTrue);
      expect(q4Entry.deltaFromLowest, 0);
      expect(q4Entry.budgetDifference, 2200);
      expect(q4Entry.isWithinBudget, isTrue);

      final q1Entry = result.entries.firstWhere((e) => e.quote.id == 'q1');
      expect(q1Entry.isHighest, isTrue);
      expect(q1Entry.deltaFromLowest, 4400);
      expect(q1Entry.budgetDifference, -2200);
      expect(q1Entry.isWithinBudget, isFalse);

      controller.dispose();
    });
  });

  group('QuoteAnalyzer', () {
    test('normalizes missing taxes, add-ons, allowances, and flags all warning categories', () {
      final ref = DateTime(2027, 1, 10);
      final qA = QuotationItem(
        id: 'a',
        reference: 'QT-A',
        vendor: 'Vendor A',
        scope: 'Tank & piping',
        amount: 1000,
        status: QuotationStatus.pending,
        validUntil: 'Jan 05, 2027',
        validityDate: DateTime(2027, 1, 5), // expired
        lineItems: const [],
        labourCost: 200,
        materialCost: 800,
        taxRatePercent: 0, // missing tax
        additionalFees: 200, // >15% of subtotal
        depositAmount: 700, // >50% of total
        exclusions: const ['Municipal permit fees'],
        optionalAddOns: const [
          QuotationAdjustmentItem(
            label: 'Sensor',
            amount: 100,
            included: true,
          ),
          QuotationAdjustmentItem(
            label: 'Service plan',
            amount: 150,
            included: false,
          ),
        ],
        allowances: const [
          QuotationAdjustmentItem(label: 'Contingency', amount: 50),
        ],
      );
      final qB = QuotationItem(
        id: 'b',
        reference: 'QT-B',
        vendor: 'Vendor B',
        contactPerson: 'Priya',
        phone: '9999999999',
        scope: 'Tank & piping',
        amount: 5900,
        status: QuotationStatus.pending,
        validUntil: 'Feb 20, 2027',
        validityDate: DateTime(2027, 2, 20),
        lineItems: const ['Tank — 5000'],
        labourCost: 1000,
        materialCost: 4000,
        taxRatePercent: 18,
        warranty: '5 years',
        depositAmount: 1000,
      );

      final report = QuoteAnalyzer.analyze(
        quotes: [qA, qB],
        normalizeMissingTax: true,
        defaultTaxRatePercent: 18,
        includeAllowances: true,
        addOnMode: AddOnInclusionMode.selectedOnly,
        referenceDate: ref,
      );

      final a = report.entries.firstWhere((e) => e.quote.id == 'a');
      // subtotal 1000 + selected add-on 100 + allowance 50 = 1150
      // normalized tax 18% of 1150 = 207
      // + additional fees 200 = 1557
      expect(a.addOnsIncluded, 100);
      expect(a.allowancesIncluded, 50);
      expect(a.normalizedTaxAmount, closeTo(207, 0.01));
      expect(a.normalizedTotal, closeTo(1557, 0.01));
      expect(a.isLowestNormalized, isTrue);

      final categories = a.warnings.map((w) => w.category).toSet();
      expect(categories, contains(QuoteWarningCategory.missingInfo));
      expect(categories, contains(QuoteWarningCategory.unusualCost));
      expect(categories, contains(QuoteWarningCategory.exclusion));
      expect(a.criticalCount, greaterThanOrEqualTo(3));

      // Include all add-ons shifts qA up by 150 * 1.18 = 177.
      final allReport = QuoteAnalyzer.analyze(
        quotes: [qA, qB],
        addOnMode: AddOnInclusionMode.includeAll,
        referenceDate: ref,
      );
      final aAll = allReport.entries.firstWhere((e) => e.quote.id == 'a');
      expect(aAll.addOnsIncluded, 250);
      expect(aAll.normalizedTotal, closeTo(1734, 0.01));
    });
  });

  group('Awards & Change Orders', () {
    test('awards quotation, prevents duplicates, tracks committed budget & COs with persistence', () async {
      final controller = ProjectController();
      // Seeded: q1 awarded 7,200; approved CO +450; pending CO +320.
      expect(controller.awards.length, 1);
      expect(controller.committedBaseBudget, 7200);
      expect(controller.approvedChangeOrdersTotal, 450);
      expect(controller.pendingChangeOrdersTotal, 320);
      expect(controller.totalCommittedBudget, 7650);
      expect(controller.remainingAfterCommitments, 50000 - 7650);

      // Awarding q1 again does not duplicate.
      await controller.awardQuotation(quotationId: 'q1');
      expect(controller.awards.length, 1);

      // Award pending quote q2 (3,450).
      final award2 = await controller.awardQuotation(
        quotationId: 'q2',
        notes: 'Approved electrical contractor',
      );
      expect(award2, isNotNull);
      expect(controller.getQuotationById('q2')!.status, QuotationStatus.approved);
      expect(controller.isQuotationAwarded('q2'), isTrue);
      expect(controller.committedBaseBudget, 10650);
      expect(controller.totalCommittedBudget, 11100);

      // Create a pending change order, then approve it.
      final co = await controller.createChangeOrder(
        awardId: award2!.id,
        title: 'Surge protector upgrade',
        reason: 'Higher capacity MCB requested',
        amountDelta: 250,
      );
      expect(co!.status, ChangeOrderStatus.pending);
      expect(controller.pendingChangeOrdersTotal, 570);
      expect(controller.totalCommittedBudget, 11100);

      await controller.updateChangeOrderStatus(co.id, ChangeOrderStatus.approved);
      expect(controller.approvedChangeOrdersTotal, 700);
      expect(controller.totalCommittedBudget, 11350);

      // Create a credit (negative) approved change order.
      final credit = await controller.createChangeOrder(
        awardId: award2.id,
        title: 'Fixture bulk discount',
        reason: 'Vendor rebate',
        amountDelta: -150,
        status: ChangeOrderStatus.approved,
      );
      expect(credit!.amountDelta, -150);
      expect(controller.totalCommittedBudget, 11200);

      // Persist & reload.
      final reloaded = ProjectController();
      await reloaded.initialize();
      expect(reloaded.awards.length, 2);
      expect(reloaded.totalCommittedBudget, 11200);

      // Delete CO adjusts total committed back.
      await reloaded.deleteChangeOrder(credit.id);
      expect(reloaded.totalCommittedBudget, 11350);

      controller.dispose();
      reloaded.dispose();
    });
  });

  group('ProgressAnalyzer & Checkpoints', () {
    test('tracks 0-100% job progress, toggles checkpoints, and flags spend-vs-progress warning', () async {
      final controller = ProjectController();

      // Update job progress 0 -> 75 -> 100 and verify status sync.
      final updated75 = await controller.updateJobProgress('j1', 75);
      expect(updated75?.effectiveProgressPercent, 75);
      expect(updated75?.status, JobStatus.inProgress);

      final updated100 = await controller.updateJobProgress('j1', 100);
      expect(updated100?.effectiveProgressPercent, 100);
      expect(updated100?.status, JobStatus.done);

      final updated0 = await controller.updateJobProgress('j1', 0);
      expect(updated0?.effectiveProgressPercent, 0);
      expect(updated0?.status, JobStatus.planned);

      // Toggle milestone checkpoint on m3 (2/3 done -> 3/3 completed).
      final m3Done = await controller.toggleMilestoneCheckpoint('m3', 2);
      expect(m3Done?.completedCheckpointsCount, 3);
      expect(m3Done?.progress, 1.0);
      expect(m3Done?.status, MilestoneStatus.completed);

      // Verify spending-vs-progress warning when spend is >= 15% ahead of progress.
      final report = ProgressAnalyzer.analyze(
        rooms: const [
          RoomItem(
            id: 'rx',
            name: 'Test Room',
            category: 'Interior',
            areaSqFt: 100,
            status: RoomStatus.inProgress,
            progress: 0.20,
            allocatedBudget: 1000,
            spentAmount: 800,
            icon: Icons.home_outlined,
          ),
        ],
        jobs: const [],
        milestones: const [],
        totalBudget: 1000,
        totalExpenses: 800,
      );
      expect(report.hasProjectWarning, isTrue);
      expect(report.spendGapPct, 60);
      expect(report.warnedRooms.length, 1);
      expect(report.warningMessage, contains('Spending (80%)'));

      // Persists job progress & checkpoints across reload.
      final reloaded = ProjectController();
      await reloaded.initialize();
      expect(reloaded.getJobById('j1')!.effectiveProgressPercent, 0);
      expect(
        reloaded.milestones
            .firstWhere((m) => m.id == 'm3')
            .completedCheckpointsCount,
        3,
      );

      controller.dispose();
      reloaded.dispose();
    });
  });

  group('AuthService & SessionManager', () {
    test('stores only salted password hashes and locks out repeated failures', () async {
      final service = AuthService(
        latency: Duration.zero,
        maxFailedAttempts: 3,
        lockoutDuration: const Duration(seconds: 20),
        hashIterations: 16,
      );

      final first = await service.signIn(
        username: 'admin',
        password: 'wrongpassword',
        rememberMe: false,
      );
      expect(first.isSuccess, isFalse);
      expect(first.errorCode, AuthErrorCode.invalidCredentials);

      final prefs = await SharedPreferences.getInstance();
      final accountsRaw = prefs.getString('auth_local_accounts') ?? '';
      expect(accountsRaw.isNotEmpty, isTrue);
      expect(accountsRaw.contains('password123'), isFalse);

      await service.signIn(
        username: 'admin',
        password: 'wrongpassword',
        rememberMe: false,
      );
      final locked = await service.signIn(
        username: 'admin',
        password: 'wrongpassword',
        rememberMe: false,
      );
      expect(locked.isSuccess, isFalse);
      expect(locked.errorCode, AuthErrorCode.accountLocked);
      expect(locked.lockoutDuration, isNotNull);
    });

    test('remembered session restores across instances and clears expired sessions', () async {
      final manager = SessionManager();
      final session = await manager.createSession(
        user: const AuthUser(
          username: 'admin',
          displayName: 'Administrator',
          role: 'Planner',
        ),
        rememberMe: true,
      );
      expect(session.isExpired, isFalse);

      final freshManager = SessionManager();
      final restored = await freshManager.restoreSession();
      expect(restored.expired, isFalse);
      expect(restored.session?.user.username, 'admin');

      final prefs = await SharedPreferences.getInstance();
      final expiredJson = session.toJson()
        ..['expiresAt'] = DateTime.now()
            .subtract(const Duration(minutes: 5))
            .toUtc()
            .toIso8601String();
      await prefs.setString('auth_active_session', jsonEncode(expiredJson));

      final expiredManager = SessionManager();
      final expiredResult = await expiredManager.restoreSession();
      expect(expiredResult.session, isNull);
      expect(expiredResult.expired, isTrue);
      expect(prefs.getString('auth_active_session'), isNull);
    });
  });

  group('Login, Dashboard Navigation, Protected Screens & Logout UI', () {
    testWidgets('Login screen validates input and toggles password visibility', (tester) async {
      await tester.pumpWidget(
        RainWaterApp(
          authService: AuthService(latency: Duration.zero, hashIterations: 16),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Please enter your username'), findsOneWidget);
      expect(find.text('Please enter your password'), findsOneWidget);

      EditableText passwordEditable() => tester.widget<EditableText>(
            find.descendant(
              of: find.byKey(const ValueKey('login_password_field')),
              matching: find.byType(EditableText),
            ),
          );

      expect(passwordEditable().obscureText, isTrue);
      await tester.tap(find.byKey(const ValueKey('login_password_visibility_toggle')));
      await tester.pumpAndSettle();
      expect(passwordEditable().obscureText, isFalse);
    });

    testWidgets('Valid login shows dashboard summaries, navigates all 9 sections, refreshes session, and logs out', (tester) async {
      final service = AuthService(
        latency: const Duration(milliseconds: 250),
        hashIterations: 16,
      );

      await tester.pumpWidget(RainWaterApp(authService: service));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const ValueKey('login_username_field')), 'admin');
      await tester.enterText(find.byKey(const ValueKey('login_password_field')), 'password123');
      await tester.tap(find.byKey(const ValueKey('login_remember_me_checkbox')));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('login_submit_button')));
      await tester.pump();

      expect(find.text('Signing in...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      // Dashboard summaries.
      expect(find.text('RainWater'), findsOneWidget);
      expect(find.text('Signed in as admin'), findsOneWidget);
      expect(find.text(r'$50,000'), findsOneWidget);
      expect(find.text(r'$36,100'), findsOneWidget);
      expect(find.text(r'$13,900'), findsOneWidget);

      // Helper scoped to the bottom navigation bar to avoid matching quick-nav cards.
      Future<void> tapBottomTab(String label) async {
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('bottom_nav_bar')),
            matching: find.text(label),
          ),
        );
        await tester.pumpAndSettle();
      }

      // Test Global Search across modules and CSV export dialog.
      await tester.tap(find.byKey(const ValueKey('global_search_button')));
      await tester.pumpAndSettle();
      expect(find.text('Global Search'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('global_search_input')),
        'gutter',
      );
      await tester.pumpAndSettle();
      expect(find.text('Install gutter leaf guards'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('global_search_export_csv_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('csv_export_preview_text')), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Navigate primary bottom bar tabs.
      await tapBottomTab('Rooms');
      expect(find.text('Living Room'), findsOneWidget);

      // Search rooms, create -> view -> edit -> delete with confirmation.
      await tester.enterText(
        find.byKey(const ValueKey('rooms_search_field')),
        'Kitchen',
      );
      await tester.pumpAndSettle();
      expect(find.text('Kitchen'), findsOneWidget);
      expect(find.text('Living Room'), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('rooms_search_field')),
        '',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('rooms_create_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('room_name_field')),
        'Study Room',
      );
      await tester.enterText(
        find.byKey(const ValueKey('room_description_field')),
        'Acoustic panels and daylight desk lighting.',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('room_budget_field')),
        200,
      );
      await tester.enterText(
        find.byKey(const ValueKey('room_budget_field')),
        '4800',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('room_save_button')),
        200,
      );
      await tester.tap(find.byKey(const ValueKey('room_save_button')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Study Room'), 200);
      expect(find.text('Study Room'), findsOneWidget);

      // View room details & edit.
      await tester.tap(find.text('Study Room'));
      await tester.pumpAndSettle();
      expect(find.text('Room Details'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('room_detail_edit_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('room_name_field')),
        'Home Office',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('room_save_button')),
        200,
      );
      await tester.tap(find.byKey(const ValueKey('room_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('Home Office'), findsOneWidget);

      // Confirm deletion.
      await tester.tap(find.byKey(const ValueKey('room_detail_delete_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('room_confirm_delete_button')));
      await tester.pumpAndSettle();
      expect(find.text('Home Office'), findsNothing);

      await tapBottomTab('Jobs');
      expect(find.text('Install gutter leaf guards'), findsOneWidget);

      // Exercise Job CRUD: create -> view -> change status -> edit -> delete.
      await tester.tap(find.byKey(const ValueKey('jobs_create_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('job_name_field')),
        'Fit overflow valve',
      );
      await tester.enterText(
        find.byKey(const ValueKey('job_description_field')),
        'Connect brass overflow valve to garden recharge line.',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('job_contractor_field')),
        200,
      );
      await tester.enterText(
        find.byKey(const ValueKey('job_contractor_field')),
        'Vikram P.',
      );
      await tester.enterText(
        find.byKey(const ValueKey('job_budget_field')),
        '950',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('job_save_button')),
        200,
      );
      await tester.tap(find.byKey(const ValueKey('job_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('Fit overflow valve'), findsOneWidget);

      await tester.tap(find.text('Fit overflow valve'));
      await tester.pumpAndSettle();
      expect(find.text('Job Details'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('job_detail_progress_card')),
        200,
      );
      expect(find.byKey(const ValueKey('job_detail_progress_slider')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('job_progress_preset_75')));
      await tester.pumpAndSettle();
      expect(find.text('75%'), findsWidgets);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('job_detail_status_blocked')),
        200,
      );
      await tester.tap(find.byKey(const ValueKey('job_detail_status_blocked')));
      await tester.pumpAndSettle();
      expect(find.text('Blocked'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('job_detail_edit_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('job_name_field')),
        'Fit brass overflow valve',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('job_save_button')),
        200,
      );
      await tester.tap(find.byKey(const ValueKey('job_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('Fit brass overflow valve'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('job_detail_delete_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('job_confirm_delete_button')));
      await tester.pumpAndSettle();
      expect(find.text('Fit brass overflow valve'), findsNothing);

      await tapBottomTab('Timeline');
      expect(find.text('Schedule Progress'), findsOneWidget);
      expect(find.byKey(const ValueKey('timeline_conflicts_banner')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('timeline_view_toggle')),
        200,
      );
      await tester.tap(find.text('Gantt Chart'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('timeline_gantt_scroll')), findsOneWidget);

      await tester.tap(find.text('Chronological'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('timeline_history_card')),
        250,
      );
      expect(find.text('Change History'), findsOneWidget);
      expect(find.byKey(const ValueKey('timeline_undo_button')), findsOneWidget);

      // Navigate remaining sections via More tab.
      await tapBottomTab('More');
      await tester.tap(find.byKey(const ValueKey('more_nav_quotation')));
      await tester.pumpAndSettle();
      expect(find.text('AquaFlow Systems'), findsOneWidget);

      // Create -> View -> Edit -> Delete contractor quotation.
      await tester.tap(find.byKey(const ValueKey('quotations_create_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('quote_vendor_field')),
        'ClearDrop Contractors',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('quote_scope_field')),
        200,
      );
      await tester.enterText(
        find.byKey(const ValueKey('quote_scope_field')),
        'Roof gutter upgrade and filter box',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('quote_labour_field')),
        200,
      );
      await tester.enterText(
        find.byKey(const ValueKey('quote_labour_field')),
        '800',
      );
      await tester.enterText(
        find.byKey(const ValueKey('quote_material_field')),
        '1200',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('quote_save_button')),
        200,
      );
      await tester.tap(find.byKey(const ValueKey('quote_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('ClearDrop Contractors'), findsOneWidget);

      await tester.tap(find.text('ClearDrop Contractors'));
      await tester.pumpAndSettle();
      expect(find.text('Itemized Work Scope'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('quote_detail_delete_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('quote_confirm_delete_button')));
      await tester.pumpAndSettle();
      expect(find.text('ClearDrop Contractors'), findsNothing);

      // Open side-by-side Quote Comparison screen.
      await tester.tap(find.byKey(const ValueKey('quotations_compare_button')));
      await tester.pumpAndSettle();
      expect(find.text('Compare Quotations'), findsOneWidget);
      expect(find.byKey(const ValueKey('compare_lowest_banner')), findsOneWidget);
      expect(find.byKey(const ValueKey('compare_side_by_side_table')), findsOneWidget);
      expect(find.text('Total cost'), findsOneWidget);
      expect(find.text('Budget difference'), findsOneWidget);
      expect(find.text('Labour cost'), findsOneWidget);
      expect(find.text('Material cost'), findsOneWidget);
      expect(find.text('Exclusions'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Open Quote Analysis screen.
      await tester.tap(find.byKey(const ValueKey('quotations_analyze_button')));
      await tester.pumpAndSettle();
      expect(find.text('Quote Analysis'), findsOneWidget);
      expect(find.byKey(const ValueKey('analysis_controls_card')), findsOneWidget);
      expect(find.byKey(const ValueKey('analysis_lowest_kpi')), findsOneWidget);
      expect(find.byKey(const ValueKey('analysis_warnings_kpi')), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Open Awards & Change Orders screen.
      await tester.tap(find.byKey(const ValueKey('quotations_awards_button')));
      await tester.pumpAndSettle();
      expect(find.text('Awards & Change Orders'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('awards_committed_budget_card')),
        findsOneWidget,
      );
      expect(find.text('Award History'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tapBottomTab('More');
      await tester.tap(find.byKey(const ValueKey('more_nav_payments')));
      await tester.pumpAndSettle();
      expect(find.text('Living Room Flooring & Trim'), findsOneWidget);

      await tapBottomTab('More');
      await tester.tap(find.byKey(const ValueKey('more_nav_shopping')));
      await tester.pumpAndSettle();
      expect(find.text('Stainless Gutter Mesh Roll'), findsOneWidget);

      await tapBottomTab('More');
      await tester.tap(find.byKey(const ValueKey('more_nav_reports')));
      await tester.pumpAndSettle();
      expect(find.text('Expenses by Category'), findsOneWidget);

      await tapBottomTab('More');
      await tester.tap(find.byKey(const ValueKey('more_nav_settings')));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);

      // Navigate to Projects and exercise create -> view -> edit -> delete.
      await tapBottomTab('More');
      await tester.tap(find.byKey(const ValueKey('more_nav_projects')));
      await tester.pumpAndSettle();
      expect(find.text('Greenfield Rainwater & Home Remodel'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('projects_create_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('project_name_field')),
        'Garden Cistern',
      );
      await tester.enterText(
        find.byKey(const ValueKey('project_description_field')),
        'Underground rainwater storage for lawn irrigation.',
      );
      await tester.enterText(
        find.byKey(const ValueKey('project_location_field')),
        'Koramangala, Bengaluru',
      );
      await tester.enterText(
        find.byKey(const ValueKey('project_budget_field')),
        '12000',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('project_save_button')),
        200,
      );
      await tester.tap(find.byKey(const ValueKey('project_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('Garden Cistern'), findsOneWidget);

      // View details & edit.
      await tester.tap(find.text('Garden Cistern'));
      await tester.pumpAndSettle();
      expect(find.text('Project Details'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('project_detail_edit_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('project_name_field')),
        'Garden Cistern v2',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('project_save_button')),
        200,
      );
      await tester.tap(find.byKey(const ValueKey('project_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('Garden Cistern v2'), findsOneWidget);

      // Delete project with confirmation dialog.
      await tester.tap(find.byKey(const ValueKey('project_detail_delete_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('project_confirm_delete_button')));
      await tester.pumpAndSettle();
      expect(find.text('Garden Cistern v2'), findsNothing);

      // Protected Account & Session screen.
      await tester.tap(find.byKey(const ValueKey('dashboard_account_button')));
      await tester.pumpAndSettle();
      expect(find.text('Account & Session'), findsOneWidget);
      expect(find.text('Active session'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('account_refresh_session_button')));
      await tester.pumpAndSettle();
      expect(find.text('Session refreshed successfully.'), findsOneWidget);

      // Confirm logout.
      await tester.tap(find.byKey(const ValueKey('account_logout_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('account_confirm_logout_button')));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('You have been signed out.'), findsOneWidget);

      final checkbox = tester.widget<Checkbox>(
        find.byKey(const ValueKey('login_remember_me_checkbox')),
      );
      expect(checkbox.value, isTrue);

      final usernameField = tester.widget<TextFormField>(
        find.byKey(const ValueKey('login_username_field')),
      );
      expect(usernameField.controller?.text, 'admin');
    });

    testWidgets('AuthGuard blocks protected content when unauthenticated', (tester) async {
      final controller = AuthController(
        authService: AuthService(latency: Duration.zero, hashIterations: 16),
      );
      await controller.initialize();

      await tester.pumpWidget(
        MaterialApp(
          home: AuthGuard(
            authController: controller,
            child: const Scaffold(body: Text('SECRET_DASHBOARD')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('SECRET_DASHBOARD'), findsNothing);
      expect(find.text('Welcome back'), findsOneWidget);
      controller.dispose();
    });
  });
}
