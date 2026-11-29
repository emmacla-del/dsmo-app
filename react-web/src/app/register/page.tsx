"use client";

import { Fragment, useEffect, useRef, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useLocale, useTranslations } from "next-intl";
import { useQuery } from "@tanstack/react-query";
import {
  apiErrorCode,
  apiValidationFields,
  ApiError,
  checkEmailAvailable,
  getDepartmentsByRegion,
  getRegions,
  getSectors,
  getSubdivisionsByDepartment,
  registerCompany,
  type RegisterCompanyPayload,
} from "@/lib/api-client";
import {
  ENTITY_CONFIGS,
  REGISTRATION_STEPS,
  REGISTRATION_STEP_IDS,
  entityApiValue,
  isFieldVisible as checkFieldVisible,
  entityFieldLabel,
  pruneEntityDataForType,
  resolveAddress,
  resolveCompanyName,
  resolveMainActivity,
  visibleEntityDataForType,
  yearOptions,
  type EntityField,
  type EntityType,
  type RegistrationStepId,
} from "@/lib/register-constants";
import {
  isPlausibleEmail,
  isSectionComplete,
  type RegRespondentState,
  type RegState,
  type SubdivisionsStatus,
} from "@/lib/register-completeness";
import {
  optionalEntityFields,
  requiredEntityGroups,
} from "@/lib/register-entity-sections";
import { asUiLocale, localized } from "@/lib/register-i18n";
import { dateForCalendar, dateFromCalendar } from "@/lib/register-date";
import { sectorLabel } from "@/lib/display-labels";
import { branchesFor, dropUnofferedBranch } from "@/lib/register-activity";
import {
  branchList,
  departmentList,
  regionList,
  subdivisionList,
  subdivisionsStatusOf,
} from "@/lib/register-reference";
import { bundledSubdivisions } from "@/lib/location-nomenclature";
import {
  firstIncompleteWithin,
  railItemState,
  railStateLabelKey,
  type RailItemState,
} from "@/lib/register-rail";
import {
  lastFieldId,
  missingFieldsToReport,
  type NameResolvers,
} from "@/lib/register-required";
import {
  REGISTER_DRAFT_SAVE_DEBOUNCE_MS,
  clearStoredDraft,
  draftHasData,
  loadStoredDraft,
  restoredReached,
  saveStoredDraftJson,
  toDraft,
} from "@/lib/register-draft";
import {
  AREA_OPTIONS,
  RESPONDENT_FUNCTION_OTHER,
  functionFitsEntityType,
  getRespondentFunctionOptions,
} from "@/lib/register-options";
import { saveLoginIdentifier } from "@/lib/login-handoff";
import { enqueueSignup, getQueuedSignups } from "@/lib/registration-outbox";
import { isValidCameroonPhone, normalizeCameroonPhone } from "@/lib/cameroon-phone";
import { isValidDayMonthYear } from "@/lib/onefop-validation";
import {
  passwordStrength,
  passwordStrengthBand,
  validatePassword,
} from "@/lib/password-strength";
import { sectionSummary, summaryRows, type SummaryState } from "@/lib/register-summary";
import { AuthFrame } from "@/components/auth/AuthFrame";
import { BlankOption } from "@/components/auth/BlankOption";
import { ConfirmDialog } from "@/components/auth/ConfirmDialog";
import { FormRow, type FieldSize } from "@/components/auth/FormRow";
import { PasswordRequirementHint } from "@/components/auth/PasswordRequirementHint";
import { PasswordVisibilityToggle } from "@/components/auth/PasswordVisibilityToggle";
import { RegistrationReview } from "@/components/auth/RegistrationReview";
import { StepHeader } from "@/components/auth/StepHeader";
import { WizardRail } from "@/components/wizard/WizardRail";
import { useDialogFocus } from "@/lib/use-dialog-focus";
import { WizardStepList, type WizardStepState } from "@/components/wizard/WizardStepList";

// CAM-LEAP public self-registration wizard.

const STEPS = REGISTRATION_STEP_IDS;
const LAST_INDEX = STEPS.length - 1;

// How long a reset notice stays on screen. Long enough to read a sentence,
// short enough not to sit over the form the respondent went back to.
const SNACKBAR_MS = 6000;

// validatePassword returns a code. The sentence the respondent reads is the
// catalogue's, in the active language.
// The longest option list shown as radio buttons rather than a dropdown.
// Beyond five, the list pushes the rest of the step down more than a
// dropdown costs in clicks.
const MAX_RADIO_OPTIONS = 5;

function newClientRequestId(): string {
  if (typeof crypto.randomUUID === "function") return crypto.randomUUID();
  const bytes = crypto.getRandomValues(new Uint8Array(16));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  const hex = Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0"));
  return `${hex.slice(0, 4).join("")}-${hex.slice(4, 6).join("")}-${hex.slice(6, 8).join("")}-${hex.slice(8, 10).join("")}-${hex.slice(10).join("")}`;
}

const PASSWORD_ERROR_KEY = {
  required: "registerPage.errorPasswordRequired",
  tooShort: "registerPage.errorPasswordTooShort",
  tooWeak: "registerPage.errorPasswordTooWeak",
} as const;

const PASSWORD_STRENGTH_KEY = {
  weak: "registerPage.passwordStrengthWeak",
  medium: "registerPage.passwordStrengthMedium",
  strong: "registerPage.passwordStrengthStrong",
  veryStrong: "registerPage.passwordStrengthVeryStrong",
} as const;

// The notice for an answer that is present but in the wrong shape (an email
// without a domain, a phone that is not 9 digits), shown by Continuer.
const FORMAT_NOTICE_ID = "reg-format-notice";
// Controls answered by picking rather than typing; a missing one asks for a
// choice. Step-3 fields are told apart by their kind (isChoiceField).
const CHOICE_FIELD_IDS = new Set([
  "reg-entity-type",
  "reg-function",
  "reg-region",
  "reg-department",
  "reg-subdivision",
  "reg-area",
]);

// Step 1 radio list: one row per structure type, in respondent-facing order.
// Labels avoid administrative codes (CTD/ONG/CFP); the two types whose plain
// label is ambiguous carry a short hint. Replaces the former public/private
// two-state classification flow, which was UI-only and never reached the payload.
// No hint line under any option: the wizard carries no hints (owner,
// 2026-10-15). The labels have to stand on their own.
const ENTITY_TYPE_OPTIONS: { type: EntityType; labelKey: string }[] = [
  { type: "enterprise", labelKey: "registerPage.entityOptionEnterprise" },
  { type: "cooperative", labelKey: "registerPage.entityOptionCooperative" },
  { type: "ong", labelKey: "registerPage.entityOptionOng" },
  { type: "administration", labelKey: "registerPage.entityOptionAdministration" },
  { type: "ctd", labelKey: "registerPage.entityOptionCtd" },
  { type: "projectProgram", labelKey: "registerPage.entityOptionProjectProgram" },
  { type: "vocationalTraining", labelKey: "registerPage.entityOptionVocationalTraining" },
];

// A field inside the optional disclosure is not focusable while that
// disclosure is closed. Open it before focusing, so an invalid optional
// phone can still be reached from the error path.
function openDetailsAround(el: Element | null) {
  const details = el?.closest("details");
  if (details instanceof HTMLDetailsElement && !details.open) details.open = true;
}

// A control the respondent types or picks a value in -- as opposed to the
// continue button, the eye toggle or the rail. Leaving one is what lets its
// format rule speak (see leftFieldError).
function isFormField(el: Element): boolean {
  return (
    el instanceof HTMLInputElement ||
    el instanceof HTMLSelectElement ||
    el instanceof HTMLTextAreaElement
  );
}

// « Effacer le brouillon » starts the form again from nothing. Remounting the
// wizard under a new key is what makes that complete: every answer, flag,
// cursor and in-flight request belongs to the old instance and goes with it,
// so no field can be forgotten by a hand-written reset. The stored draft is
// cleared first, so the new instance finds none to restore.
export default function RegisterPage() {
  const [run, setRun] = useState(0);
  return <RegisterWizard key={run} onRestart={() => setRun((n) => n + 1)} />;
}

// The rail's state names, in the shared step list's words.
const RAIL_TO_STEP_STATE = {
  done: "done",
  current: "current",
  currentComplete: "currentComplete",
  revealed: "inProgress",
  locked: "locked",
} as const satisfies Record<RailItemState, WizardStepState>;

function RegisterWizard({ onRestart }: { onRestart: () => void }) {
  const t = useTranslations();
  // The language the questionnaire's own strings are read in -- field labels,
  // hints, option answers and the entity type's name. They are {fr, en} data
  // in register-constants.ts / register-options.ts rather than catalogue
  // keys (see register-i18n.ts), so they need the locale, not just `t`.
  // Source of truth: the NEXT_LOCALE cookie, read server-side in
  // src/i18n/request.ts and handed down by NextIntlClientProvider.
  const locale = asUiLocale(useLocale());
  const router = useRouter();
  // Retained in the saved-draft format so older drafts restore cleanly.
  // Sections are all visible regardless of these cursor values.
  const [reached, setReached] = useState(0);
  const [current, setCurrent] = useState(0);
  const [certified, setCertified] = useState(false);
  // Set when Soumettre is pressed with the box unticked. The error it shows
  // is re-derived from `certified`, so ticking the box clears it.
  const [certifyFlagged, setCertifyFlagged] = useState(false);
  const [draftRestored, setDraftRestored] = useState(false);
  // The section a restored draft landed on. The notice saying so, with its
  // « Effacer le brouillon », stays on that section until the respondent
  // moves on (canvas, option D); null once there is nothing to say.
  const [draftNoticeIndex, setDraftNoticeIndex] = useState<number | null>(null);
  const [confirmClearDraft, setConfirmClearDraft] = useState(false);
  // The steps drawer below 1024px, the questionnaires' own (.cam-sheet*).
  const [stepsSheetOpen, setStepsSheetOpen] = useState(false);
  const stepsSheetRef = useRef<HTMLDivElement>(null);
  // Item 11: the DOM ids of the fields a trigger has flagged. Only a FLAG is
  // stored, never an error message -- whether a flagged field still shows one
  // is re-derived from its value on every render, so an error clears the
  // moment the field is filled without anything having to remember to clear
  // it. Nothing is flagged until a trigger fires, which is what keeps errors
  // off fields the respondent has not reached yet.
  const [flaggedIds, setFlaggedIds] = useState<readonly string[]>([]);
  // The control Continuer last found in the wrong shape. Like flaggedIds, a
  // flag only: the message is re-derived from the values (formatFailure), so
  // it goes the moment the answer is corrected.
  const [formatFlagId, setFormatFlagId] = useState<string | null>(null);
  // How many fields Continuer found missing, for the one sentence a screen
  // reader hears when it is pressed. Set by the click, not derived: the
  // sentence must not be re-announced each time one of the fields is filled.
  const [missingAnnounced, setMissingAnnounced] = useState(0);
  const [leaveTo, setLeaveTo] = useState<string | null>(null);
  const [pendingEntityType, setPendingEntityType] = useState<EntityType | null>(null);
  const [snackbar, setSnackbar] = useState<string | null>(null);
  // The DOM ids of the fields the respondent has left at least once. A field
  // with a format rule (email, phones) says what is wrong with its answer
  // under the control as soon as it is left, rather than waiting for
  // Continuer. A flag only, like flaggedIds: the message is re-derived from
  // the value, so it goes the moment the answer is corrected.
  const [leftIds, setLeftIds] = useState<readonly string[]>([]);
  // Focus the heading after a review edit jump so the respondent knows where
  // they landed in the continuous form.
  //
  // A ref, not state: it must not cause a render. Navigation that has to
  // focus a specific control instead (a failed submit lands on the failing
  // field) leaves it false. Set only when `current` actually changes, since
  // the effect only runs then -- a flag left set would steal focus later.
  const headingFocusPendingRef = useRef(false);
  // Set when a change must reach storage now rather than after the debounce.
  const forceSaveRef = useRef(false);
  const [entityType, setEntityType] = useState<EntityType | null>(null);
  const firstEntityRadioRef = useRef<HTMLInputElement>(null);
  // The optional-details disclosure on the organisation step. Closed until
  // the respondent opens it, or until a restored answer is sitting inside it.
  const optionalDetailsRef = useRef<HTMLDetailsElement>(null);
  const optionalClosedByUser = useRef(false);
  const optionalTypeSeen = useRef<EntityType | null>(null);
  const [respondent, setRespondent] = useState<RegRespondentState>({
    firstName: "",
    lastName: "",
    function: "",
    functionOther: "",
    email: "",
    phone1: "",
    phone2: "",
  });
  const [emailAvailable, setEmailAvailable] = useState<boolean | null>(null);
  // The availability check could not be made (network, server). Shown as a
  // neutral note, never as an error: it blocks nothing, and the server
  // still refuses a duplicate address at submission.
  const [emailCheckFailed, setEmailCheckFailed] = useState(false);
  const [entityData, setEntityData] = useState<Record<string, string>>({});
  const [regionId, setRegionId] = useState("");
  const [departmentId, setDepartmentId] = useState("");
  const [subdivisionId, setSubdivisionId] = useState("");
  const [area, setArea] = useState("");
  const [password, setPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [obscurePassword, setObscurePassword] = useState(true);
  const [obscureConfirm, setObscureConfirm] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [submitSlow, setSubmitSlow] = useState(false);
  const [queuedOnDevice, setQueuedOnDevice] = useState(false);
  const [serverFieldErrors, setServerFieldErrors] = useState<Record<string, string>>({});
  const [submitError, setSubmitError] = useState<string | null>(null);
  const [result, setResult] = useState<{
    establishmentId?: string | null;
    companyName: string;
    status?: string | null;
    // Client time at the moment the server accepted the file -- the
    // response carries no timestamp, and Flutter's receipt does the same.
    registeredAt: Date;
  } | null>(null);
  const [idCopied, setIdCopied] = useState(false);
  // The receipt's title, focused when the receipt replaces the wizard: the
  // submit button that had focus is gone, and nothing else would tell a
  // screen-reader user the registration went through.
  const receiptTitleRef = useRef<HTMLHeadingElement>(null);
  // When the receipt was printed, for its footer line: taken as the print
  // dialog opens, so a receipt printed later carries the later time.
  const [printedAt, setPrintedAt] = useState(() => new Date());
  useEffect(() => {
    const onBeforePrint = () => setPrintedAt(new Date());
    window.addEventListener("beforeprint", onBeforePrint);
    return () => window.removeEventListener("beforeprint", onBeforePrint);
  }, []);

  useEffect(() => {
    if (!submitting) {
      setSubmitSlow(false);
      return;
    }
    const timeout = window.setTimeout(() => setSubmitSlow(true), 30_000);
    return () => window.clearTimeout(timeout);
  }, [submitting]);

  useEffect(() => {
    const onRegistrationSynced = (event: Event) => {
      const detail = (event as CustomEvent<{
        companyName: string;
        establishmentId?: string | null;
        status?: string | null;
      }>).detail;
      setQueuedOnDevice(false);
      setSubmitError(null);
      setResult({
        companyName: detail.companyName,
        establishmentId: detail.establishmentId,
        status: detail.status,
        registeredAt: new Date(),
      });
      window.scrollTo({ top: 0, behavior: "smooth" });
    };
    window.addEventListener("camleap:registration-synced", onRegistrationSynced);
    const onRegistrationAlreadyCreated = () => {
      setQueuedOnDevice(false);
      // RegistrationOutboxSync owns the success notice. Clear any stale form
      // error so the page doesn't present the recovered submission as failed.
      setSubmitError(null);
    };
    const onRegistrationEmailExists = () => {
      setQueuedOnDevice(false);
      setEmailAvailable(false);
      setSubmitError(null);
      const respondentIndex = STEPS.indexOf("respondent");
      if (current !== respondentIndex) headingFocusPendingRef.current = true;
      setCurrent(respondentIndex);
      window.setTimeout(() => document.getElementById("reg-email")?.focus(), 50);
    };
    const onRegistrationReviewConflict = () => {
      setQueuedOnDevice(false);
      setSubmitError(t("registerPage.queuedConflictReview"));
    };
    window.addEventListener("camleap:registration-already-created", onRegistrationAlreadyCreated);
    window.addEventListener("camleap:registration-email-exists", onRegistrationEmailExists);
    window.addEventListener("camleap:registration-review-conflict", onRegistrationReviewConflict);
    return () => {
      window.removeEventListener("camleap:registration-synced", onRegistrationSynced);
      window.removeEventListener("camleap:registration-already-created", onRegistrationAlreadyCreated);
      window.removeEventListener("camleap:registration-email-exists", onRegistrationEmailExists);
      window.removeEventListener("camleap:registration-review-conflict", onRegistrationReviewConflict);
    };
  }, [current, t]);

  useEffect(() => {
    let active = true;
    void getQueuedSignups()
      .then((queued) => {
        if (active && queued.length > 0) setQueuedOnDevice(true);
      })
      .catch(() => {
        // The global sync notice reports an unreadable queue; don't block the form here.
      });
    return () => {
      active = false;
    };
  }, []);

  const config = entityType ? ENTITY_CONFIGS[entityType] : null;

  const [regionName, setRegionName] = useState("");
  const [departmentName, setDepartmentName] = useState("");
  const [subdivisionName, setSubdivisionName] = useState("");
  // The chosen branch's names, kept for a restored draft whose branch list
  // has not loaded yet. The English one so the review can show the branch in
  // the reader's language, as the picker does (B10).
  const [branchName, setBranchName] = useState("");
  const [branchNameEn, setBranchNameEn] = useState("");

  const regionsQuery = useQuery({
    queryKey: ["locations", "regions"],
    queryFn: getRegions,
    refetchInterval: (query) => (query.state.status === "error" ? 30_000 : false),
  });
  const departmentsQuery = useQuery({
    queryKey: ["locations", "departments", regionId],
    queryFn: () => getDepartmentsByRegion(regionId),
    enabled: !!regionId,
    refetchInterval: (query) => (query.state.status === "error" ? 30_000 : false),
  });
  const subdivisionsQuery = useQuery({
    queryKey: ["locations", "subdivisions", departmentId],
    queryFn: () => getSubdivisionsByDepartment(departmentId),
    enabled: !!departmentId,
    refetchInterval: (query) => (query.state.status === "error" ? 30_000 : false),
  });
  const sectorsQuery = useQuery({
    queryKey: ["sectors"],
    queryFn: getSectors,
    // Reference data is required to finish registration. Keep recovering from
    // a temporary API/database outage while the form is open, rather than
    // leaving the respondent stranded after React Query's initial retries.
    refetchInterval: (query) => (query.state.status === "error" ? 30_000 : false),
  });

  // The four required reference lists, read from the copies bundled with the
  // app until the API answers (src/lib/register-reference.ts). Each select
  // therefore has something to offer from the first render, as the sector and
  // the year beside them always had; a live answer replaces the bundled list
  // for the rest of the session, so a referential edit is still picked up.
  const branches = branchList(sectorsQuery);
  const regions = regionList(regionsQuery);
  const departments = departmentList(departmentsQuery, regionId);
  const subdivisions = subdivisionList(subdivisionsQuery, departmentId);

  // The subdivision list's four distinct states. "No subdivision selected" and
  // "this department has no subdivisions to select" must not collapse into one
  // another: the first has to block, the second must not, or a department the
  // server has no arrondissements for would strand the respondent here. See
  // SubdivisionsStatus for the full reasoning.
  const subdivisionsStatus: SubdivisionsStatus = subdivisionsStatusOf(
    departmentId,
    subdivisionsQuery,
    departmentId ? bundledSubdivisions(departmentId) : [],
  );

  // Immutable snapshot handed to the pure completeness checks. Assembled here
  // rather than inside isSectionComplete so that function never touches a hook.
  const regState: RegState = {
    entityType,
    respondent,
    emailAvailable,
    entityData,
    regionId,
    departmentId,
    subdivisionId,
    subdivisionsStatus,
    area,
    password,
    confirmPassword,
  };

  // Debounced email availability check
  useEffect(() => {
    const email = respondent.email.trim();
    const handle = setTimeout(() => {
      setEmailCheckFailed(false);
      // Only an address that could exist is worth asking about: a "✓
      // available" next to "name@domain" without its ".cm" read as approval.
      if (!isPlausibleEmail(email)) {
        setEmailAvailable(null);
        return;
      }
      checkEmailAvailable(email)
        .then((r) => setEmailAvailable(r.available))
        .catch(() => {
          setEmailAvailable(null);
          setEmailCheckFailed(true);
        });
    }, 400);
    return () => clearTimeout(handle);
  }, [respondent.email]);

  function setEntityField(key: string, value: string) {
    // A new sector drops a branch that belongs to another one.
    setEntityData((prev) =>
      dropUnofferedBranch({ ...prev, [key]: value }, branches, entityType)
    );
    if (key === "branchId") {
      const picked = branches.find((s) => s.id === value);
      setBranchName(picked?.name || "");
      setBranchNameEn(picked?.nameEn || "");
    }
  }

  function setRespondentField(key: keyof RegRespondentState, value: string) {
    setRespondent((r) => ({ ...r, [key]: value }));
  }

  function isFieldVisible(field: { key?: string; dependsOn?: string; dependsValue?: string }): boolean {
    return checkFieldVisible(field as import("@/lib/register-constants").EntityField, entityData, config?.fields);
  }

  // Text for the empty <option> of a select whose list comes from the API.
  // Normally nothing: the box's arrow already says "dropdown", so no
  // "— Sélectionner —" (owner, 2026-10-15). Only a state the respondent must
  // know about is written there -- still loading, nothing to choose, or the
  // request failed. A cascade field whose parent is unanswered (`gated`) is
  // disabled and greyed, which says enough, so it stays empty too.
  function selectStatusLabel(
    query: { isFetching: boolean; isError: boolean; data?: readonly unknown[] },
    gated = false
  ): string {
    if (gated) return "";
    if ((query.data?.length ?? 0) > 0) return "";
    if (query.isFetching) return t("registerPage.loadingOptions");
    if (query.isError) return t("registerPage.loadErrorOptions");
    if ((query.data?.length ?? 0) === 0) return t("registerPage.noOptions");
    return "";
  }

  // A list with nothing in it is a dead end unless the respondent can ask for
  // it again: the select alone would only say "Échec du chargement". Shown
  // under the select, and only once the failed request has settled -- never
  // when the bundled list already offers something, where a failed refresh is
  // the app's business and not the respondent's.
  function loadRetry(
    query: { isError: boolean; isFetching: boolean; refetch: () => unknown },
    items: readonly unknown[],
  ) {
    if (items.length > 0) return null;
    if (!query.isError || query.isFetching) return null;
    return (
      <p className="field-hint" role="alert">
        {t("registerPage.loadErrorHint")}{" "}
        <button
          type="button"
          className="load-retry-button"
          onClick={() => void query.refetch()}
        >
          {t("registerPage.retryButton")}
        </button>
      </p>
    );
  }

  /**
   * One level of the location cascade. The three rows -- region, department,
   * arrondissement -- differ only in their label, the query behind them, the
   * level above that gates them, and what a new answer clears below it; every
   * other part of the row was written out three times.
   *
   * `gatedBy` is "the level above is unanswered": it greys the row, keeps the
   * prompt empty (selectStatusLabel says nothing about a list nobody can
   * reach yet) and, unless `disabled` says otherwise, disables the control.
   * A function rather than a component on purpose -- it closes over this
   * render's helpers, and a component declared here would be a new type on
   * every render, remounting the select and losing its focus.
   */
  function locationRow({
    id,
    label,
    query,
    items,
    value,
    gatedBy,
    disabled,
    hint,
    onSelect,
  }: {
    id: string;
    label: string;
    query: {
      isFetching: boolean;
      isError: boolean;
      refetch: () => unknown;
    };
    items: { id: string; name: string }[];
    value: string;
    gatedBy?: boolean;
    disabled?: boolean;
    hint?: string;
    /** The chosen id, and its name, which the review step reads back. */
    onSelect: (id: string, name: string) => void;
  }) {
    return (
      <FormRow
        htmlFor={id}
        label={label}
        required
        gated={gatedBy}
        error={fieldErrorLine(id)}
        hint={hint}
      >
        <div className="input-row">
          <select
            id={id}
            aria-required={true}
            {...invalidProps(id)}
            value={value}
            disabled={disabled ?? gatedBy}
            onChange={(e) => {
              const next = e.target.value;
              onSelect(next, items.find((item) => item.id === next)?.name || "");
            }}
          >
            <BlankOption label={selectStatusLabel({ ...query, data: items }, gatedBy)} />
            {items.map((item) => (
              <option key={item.id} value={item.id}>
                {item.name}
              </option>
            ))}
          </select>
        </div>
        {loadRetry(query, items)}
      </FormRow>
    );
  }

  // Which codes are long enough to need the middle width. Named by key
  // rather than inferred, because "it is a number written as text" describes
  // the NIU and the CNPS number but also the P.O. box, which is short.
  const CODE_FIELD_KEYS = new Set(["taxNumber", "cnpsNumber", "registrationNumber"]);

  // The organisation's own name and address. Every other field in step 3 is
  // "off": the establishment's phone is not the respondent's, and a browser
  // offering the respondent's number there would be offering the wrong one.
  const ENTITY_AUTOCOMPLETE: Record<string, string> = {
    companyName: "organization",
    address: "street-address",
  };

  function entityFieldSize(field: EntityField): FieldSize {
    if (CODE_FIELD_KEYS.has(field.key)) return "medium";
    // tel covers every phone, year the year of creation, number the share
    // capital. None of them is wider than a few characters, and a select
    // always gets the full column because its options can be long.
    if (field.kind === "tel" || field.kind === "number" || field.kind === "year") return "short";
    return "full";
  }

  // One renderer for all three field kinds in step 3, used by both the
  // per-entity subsections and the unmapped-field fallback below them, which
  // carried a second copy of this JSX.
  function renderEntityField(field: EntityField) {
    const id = `reg-entity-${field.key}`;
    const invalid = invalidProps(id);
    // A year or an amount is digits only. Not type="number": that adds
    // spinner arrows, lets the mouse wheel change a value the respondent has
    // scrolled past, and accepts "e", "-" and "1e3". A text input with a
    // numeric keypad and the non-digits filtered out keeps what is typed.
    const digitsOnly = field.kind === "number";
    const controlProps = {
      id,
      "aria-required": field.required ? true : undefined,
      ...invalidProps(id, ...(field.kind === "tel" || field.hint ? [`${id}-hint`] : [])),
      value:
        field.kind === "date"
          ? dateForCalendar(entityData[field.key])
          : entityData[field.key] ?? "",
      onChange: (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement>) =>
        setEntityField(
          field.key,
          digitsOnly
            ? e.target.value.replace(/\D/g, "")
            : field.kind === "date"
              ? dateFromCalendar(e.target.value)
              : e.target.value
        ),
    };

    // One choice among a few options: radio buttons in a fieldset named by
    // its legend, no option pre-selected (defect 19 of the 2026-10-16 VT run:
    // the promoter's sex was a two-option select). A select whose list is
    // short enough to read at a glance is shown the same way -- every answer
    // visible, one click -- and only a longer list stays a dropdown.
    const asRadios =
      field.kind === "radio" ||
      (field.kind === "select" &&
        !field.dropdown &&
        (field.options?.length ?? 0) <= MAX_RADIO_OPTIONS);
    if (asRadios) {
      // Two answers sit on one line; a longer list reads down the page.
      const inline = (field.options?.length ?? 0) <= 2;
      return (
        <fieldset
          key={field.key}
          id={id}
          className="field choice-fieldset"
          aria-required={field.required ? true : undefined}
          {...invalid}
        >
          <legend>
            {localized(field.label, locale)}
            {!field.required && <span className="field-optional-mark"> ({t("registerPage.optionalLabel")})</span>}
          </legend>
          <div className={inline ? "choice-list choice-list--inline" : "choice-list"}>
            {field.options?.map((o) => (
              <label key={o.value} className="choice-option">
                <input
                  type="radio"
                  name={id}
                  value={o.value}
                  checked={entityData[field.key] === o.value}
                  onChange={() => setEntityField(field.key, o.value)}
                />
                <span>{localized(o.label, locale)}</span>
              </label>
            ))}
          </div>
          {fieldErrorLine(id)}
        </fieldset>
      );
    }

    // A phone carries the same format hint and +237 prefix as the
    // respondent's own; any other field shows the hint its definition gives.
    const isTel = field.kind === "tel";
    const hint = isTel
      ? t("registerPage.phoneHint")
      : field.hint
        ? localized(field.hint, locale)
        : undefined;
    const hintId = hint ? `${id}-hint` : undefined;
    return (
      <FormRow
        key={field.key}
        htmlFor={id}
        label={localized(entityFieldLabel(field, entityData), locale)}
        required={field.required}
        optionalLabel={field.required ? undefined : t("registerPage.optionalLabel")}
        size={entityFieldSize(field)}
        hint={hint}
        hintId={hintId}
        error={fieldErrorLine(id)}
      >
        <div className={isTel ? "input-row input-row--phone" : "input-row"}>
          {isTel && (
            <span className="input-prefix" aria-hidden="true">+237</span>
          )}
          {field.kind === "year" ? (
            <select {...controlProps}>
              <BlankOption />
              {yearOptions(entityData[field.key]).map((y) => (
                <option key={y} value={y}>
                  {y}
                </option>
              ))}
            </select>
          ) : field.kind === "branch" ? (
            // Disabled until a sector is chosen, like the department before
            // a region: the list is that sector's branches.
            <select {...controlProps} disabled={!entityData.activitySector}>
              <BlankOption
                label={selectStatusLabel({ ...sectorsQuery, data: branches }, !entityData.activitySector)}
              />
              {branchesFor(branches, entityData.activitySector, entityType).map((b) => (
                <option key={b.id} value={b.id}>
                  {sectorLabel(b, locale)}
                </option>
              ))}
            </select>
          ) : field.kind === "select" ? (
            <select {...controlProps}>
              {/* Keep required choices unanswered by default while omitting
                  the blank option from every opened dropdown in this wizard. */}
              <BlankOption />
              {field.options?.map((o) => (
                <option key={o.value} value={o.value}>
                  {localized(o.label, locale)}
                </option>
              ))}
            </select>
          ) : (
            <input
              {...controlProps}
              type={isTel ? "tel" : field.kind === "date" ? "date" : "text"}
              autoComplete={ENTITY_AUTOCOMPLETE[field.key] ?? "off"}
              inputMode={digitsOnly ? "numeric" : isTel ? "tel" : undefined}
              placeholder={isTel ? t("registerPage.phonePlaceholder") : undefined}
            />
          )}
        </div>
        {field.kind === "branch" && loadRetry(sectorsQuery, branches)}
      </FormRow>
    );
  }

  // An answer that is there but cannot be accepted, per section: the shape
  // checks isSectionComplete applies, put into words. Asked by Continuer once
  // nothing is missing, and by the submit pass, so the step and the final
  // check say the same thing. Null when the section has nothing to object to.
  function formatFailure(step: RegistrationStepId): { message: string; focusId: string } | null {
    switch (step) {
      case "respondent": {
        if (emailAvailable === false) {
          return { message: t("registerPage.errorEmailInUse"), focusId: "reg-email" };
        }
        if (respondent.email.trim() && !isPlausibleEmail(respondent.email)) {
          return { message: t("registerPage.errorEmailFormat"), focusId: "reg-email" };
        }
        // A phone that is given must be a Cameroonian number the declaration
        // wizards will accept (cameroon-phone.ts) -- optional ones included.
        for (const [focusId, value] of [
          ["reg-phone1", respondent.phone1],
          ["reg-phone2", respondent.phone2],
        ] as const) {
          if (value.trim() && !isValidCameroonPhone(value)) {
            return { message: t("registerPage.errorPhoneFormat"), focusId };
          }
        }
        return null;
      }
      case "entityInfo": {
        for (const field of config?.fields ?? []) {
          const value = entityData[field.key]?.trim();
          if (field.kind === "tel" && isFieldVisible(field) && value && !isValidCameroonPhone(value)) {
            return { message: t("registerPage.errorPhoneFormat"), focusId: `reg-entity-${field.key}` };
          }
          if (
            field.key === "authorizationOrderDate" &&
            isFieldVisible(field) &&
            value &&
            !isValidDayMonthYear(value)
          ) {
            return { message: t("registerPage.errorAuthorizationDateFormat"), focusId: `reg-entity-${field.key}` };
          }
        }
        return null;
      }
      case "location":
        // The server needs an arrondissement, and this department's list has
        // none. Focus goes to the department, the answer that can change.
        if (departmentId && !subdivisionId && subdivisionsStatus === "empty") {
          return { message: t("registerPage.errorNoSubdivision"), focusId: "reg-department" };
        }
        return null;
      case "security": {
        const code = validatePassword(password);
        if (code) return { message: t(PASSWORD_ERROR_KEY[code]), focusId: "reg-password" };
        if (password !== confirmPassword) {
          return { message: t("registerPage.errorPasswordMismatch"), focusId: "reg-confirm-password" };
        }
        return null;
      }
      default:
        return null;
    }
  }

  // The one validation pass, run when the respondent submits.
  //
  // It replaces the per-step switch the old Suivant button ran. Every message
  // is the one that step already produced, so the wording the respondent sees
  // on a failure has not changed -- only when they see it. isSectionComplete
  // decides when a section *opens*; this decides whether the form may be
  // *sent*, which is why the two are separate and why this one may surface
  // errors.
  function firstFailure(): { index: number; message: string; focusId?: string } | null {
    if (!entityType) {
      return {
        index: STEPS.indexOf("entityType"),
        message: t("registerPage.errorEntityTypeRequired"),
      };
    }

    const respondentIndex = STEPS.indexOf("respondent");
    const respondentFields: [string, string][] = [
      ["reg-first-name", respondent.firstName],
      ["reg-last-name", respondent.lastName],
      ["reg-function", respondent.function],
      ...(respondent.function === RESPONDENT_FUNCTION_OTHER
        ? [["reg-function-other", respondent.functionOther] as [string, string]]
        : []),
      ["reg-email", respondent.email],
      ["reg-phone1", respondent.phone1],
    ];
    for (const [focusId, value] of respondentFields) {
      if (!value.trim()) {
        return { index: respondentIndex, message: t("registerPage.errorRequiredFields"), focusId };
      }
    }
    const respondentFormat = formatFailure("respondent");
    if (respondentFormat) return { index: respondentIndex, ...respondentFormat };

    if (config) {
      for (const field of config.fields) {
        if (field.required && isFieldVisible(field) && !entityData[field.key]?.trim()) {
          return {
            index: STEPS.indexOf("entityInfo"),
            message: t("registerPage.errorRequiredFields"),
            focusId: `reg-entity-${field.key}`,
          };
        }
      }
      const entityFormat = formatFailure("entityInfo");
      if (entityFormat) return { index: STEPS.indexOf("entityInfo"), ...entityFormat };
    }

    const locationIndex = STEPS.indexOf("location");
    if (!regionId) {
      return { index: locationIndex, message: t("registerPage.errorSelectRegion"), focusId: "reg-region" };
    }
    if (!departmentId) {
      return { index: locationIndex, message: t("registerPage.errorSelectDepartment"), focusId: "reg-department" };
    }
    // An arrondissement is still required, except where the department has
    // none to offer -- see SubdivisionsStatus.
    if (!subdivisionId) {
      const noList = formatFailure("location");
      return noList
        ? { index: locationIndex, ...noList }
        : { index: locationIndex, message: t("registerPage.errorSelectSubdivision"), focusId: "reg-subdivision" };
    }
    if (!area) {
      return { index: locationIndex, message: t("registerPage.errorSelectArea"), focusId: "reg-area" };
    }

    const securityIndex = STEPS.indexOf("security");
    const pwError = validatePassword(password);
    if (pwError) {
      return { index: securityIndex, message: t(PASSWORD_ERROR_KEY[pwError]), focusId: "reg-password" };
    }
    if (password !== confirmPassword) {
      return {
        index: securityIndex,
        message: t("registerPage.errorPasswordMismatch"),
        focusId: "reg-confirm-password",
      };
    }

    return null;
  }

  async function handleSubmitPress() {
    setSubmitError(null);
    const failure = firstFailure();
    if (failure) {
      const missing = STEPS.flatMap((step) =>
        missingFieldsToReport(step, regState, nameResolvers)
      );
      setFlaggedIds(missing.map((field) => field.id));
      setMissingAnnounced(missing.length);
      setFormatFlagId(failure.focusId ?? null);
      const focusId = failure.focusId;
      if (focusId) {
        setLeftIds((previous) => previous.includes(focusId)
          ? previous
          : [...previous, focusId]);
      }
      setSubmitError(failure.message);
      setReached((previous) => Math.max(previous, failure.index));
      headingFocusPendingRef.current = false;
      setCurrent(failure.index);
      requestAnimationFrame(() => {
        const control = failure.focusId ? document.getElementById(failure.focusId) : null;
        openDetailsAround(control);
        if (control) {
          control.focus();
        } else {
          firstEntityRadioRef.current?.focus();
        }
      });
      return;
    }

    if (!certified) {
      setCertifyFlagged(true);
      const box = document.getElementById("reg-certify");
      box?.focus();
      box?.scrollIntoView({ block: "nearest" });
      return;
    }

    await submit();
  }

  // Enter moves through the active step; Enter on its last field continues.
  const handleFormKeyDown = (e: React.KeyboardEvent<HTMLFormElement>) => {
    if (e.key !== "Enter") return;

    const target = e.target as HTMLElement | null;
    if (!target) return;
    const tagName = target.tagName.toLowerCase();
    // Allow default behavior for buttons and textareas
    if (tagName === "button" || tagName === "textarea" || (target as HTMLInputElement).type === "submit") {
      return;
    }

    const form = e.currentTarget;
    const selector = 'input:not([type="hidden"]):not([disabled]), select:not([disabled]), textarea:not([disabled])';
    const formFields = Array.from(form.querySelectorAll<HTMLElement>(selector)).filter(
      (el) => el.offsetParent !== null && !el.hasAttribute("aria-hidden") && el.tabIndex !== -1
    );

    const fieldIndex = formFields.indexOf(target);
    if (fieldIndex === -1) return;

    if (e.shiftKey) {
      e.preventDefault();
      if (fieldIndex > 0) {
        formFields[fieldIndex - 1].focus();
      }
    } else if (fieldIndex < formFields.length - 1) {
      e.preventDefault();
      formFields[fieldIndex + 1].focus();
    } else if (target.id && target.id === currentLastFieldId && current < LAST_INDEX) {
      e.preventDefault();
      tryContinue();
    }
  };

  const resolvedRegionName = regionName || regions.find((r) => r.id === regionId)?.name;
  const resolvedDepartmentName = departmentName || departments.find((d) => d.id === departmentId)?.name;
  const resolvedSubdivisionName = subdivisionName || subdivisions.find((s) => s.id === subdivisionId)?.name;
  const branchId = entityData.branchId ?? "";
  const pickedBranch = branchId ? branches.find((s) => s.id === branchId) : undefined;
  const resolvedBranchName = branchId ? pickedBranch?.name || branchName : "";
  const resolvedBranchNameEn = branchId ? pickedBranch?.nameEn || branchNameEn : "";

  async function submit() {
    if (queuedOnDevice) {
      setSubmitError(t("registerPage.queuedBody"));
      return;
    }
    if (!entityType || !config) {
      setSubmitError(t("registerPage.errorEntityTypeMissing"));
      return;
    }
    setSubmitting(true);
    setSubmitError(null);
    setServerFieldErrors({});
    let submissionPayload: RegisterCompanyPayload | null = null;
    try {
      // Hidden dependent fields must not reach the payload -- see
      // visibleEntityDataForType. Every read below goes through this copy.
      const visibleData = visibleEntityDataForType(entityData, entityType);

      const companyName = resolveCompanyName(visibleData, `${respondent.firstName} ${respondent.lastName}`);
      const address = resolveAddress(visibleData);
      const mainActivity = resolveMainActivity(visibleData, entityType);

      const rName = resolvedRegionName || "";
      const dName = resolvedDepartmentName || "";
      const sName = resolvedSubdivisionName || "";

      if (!rName || !dName || !sName) {
        setSubmitError(t("registerPage.errorLocationNamesMissing"));
        setSubmitting(false);
        return;
      }

      const payload: RegisterCompanyPayload = {
        clientRequestId: newClientRequestId(),
        email: respondent.email.trim(),
        password,
        firstName: respondent.firstName.trim(),
        lastName: respondent.lastName.trim(),
        role: "COMPANY",
        region: rName,
        department: dName,
        subdivision: sName,
        regionId: regionId || undefined,
        departmentId: departmentId || undefined,
        subdivisionId: subdivisionId || undefined,
        area,
        entityType: entityApiValue(entityType),
        companyName,
        // Omitted entirely for the two types whose config does not declare it
        // (administration, projectProgram) rather than sent as "".
        taxNumber: visibleData.taxNumber,
        mainActivity,
        address,
        parentCompany: visibleData.parentCompany,
        secondaryActivity: visibleData.secondaryActivity,
        cnpsNumber: visibleData.cnpsNumber,
        socialCapital: visibleData.socialCapital ? Number(visibleData.socialCapital) : undefined,
        legalStatus: visibleData.legalStatus,
        cooperativeType: visibleData.cooperativeType,
        yearOfCreation: visibleData.yearOfCreation,
        ctdType: visibleData.ctdType,
        projectNature: visibleData.projectNature,
        mainMission: visibleData.mainMission,
        registrationNumber: visibleData.registrationNumber,
        // The branch is sent twice: the row's id (Company.sectorId) and its
        // French name (Company.branch), which pre-fills the form's « Branche
        // d'activité ». Neither for VT, which does not ask it.
        branch: visibleData.branchId ? resolvedBranchName || undefined : undefined,
        poBox: visibleData.poBox,
        phone: visibleData.phone ? normalizeCameroonPhone(visibleData.phone) : visibleData.phone,
        phone2: visibleData.phone2 ? normalizeCameroonPhone(visibleData.phone2) : visibleData.phone2,
        sigle: visibleData.sigle,
        cfpType: visibleData.cfpType,
        educationSystem: visibleData.educationSystem,
        functionalStatus: visibleData.functionalStatus,
        authorizationStatus: visibleData.authorizationStatus,
        authorizationYear: visibleData.authorizationYear,
        authorizationOrderNumber: visibleData.authorizationOrderNumber,
        authorizationOrderDate: visibleData.authorizationOrderDate,
        nonFunctionalReason: visibleData.nonFunctionalReason,
        nonFunctionalReasonOther: visibleData.nonFunctionalReasonOther,
        promoterName: visibleData.promoterName,
        promoterSex: visibleData.promoterSex,
        promoterPhone1: visibleData.promoterPhone1 ? normalizeCameroonPhone(visibleData.promoterPhone1) : visibleData.promoterPhone1,
        promoterPhone2: visibleData.promoterPhone2 ? normalizeCameroonPhone(visibleData.promoterPhone2) : visibleData.promoterPhone2,
        sectorId: visibleData.branchId || undefined,
        respondentFunction:
          respondent.function === RESPONDENT_FUNCTION_OTHER
            ? respondent.functionOther.trim()
            : respondent.function,
        respondentPhone: normalizeCameroonPhone(respondent.phone1),
        respondentPhone2: respondent.phone2 ? normalizeCameroonPhone(respondent.phone2) : undefined,
      };
      submissionPayload = payload;

      if (typeof navigator !== "undefined" && !navigator.onLine) {
        try {
          await enqueueSignup(payload);
          setQueuedOnDevice(true);
          setSubmitError(t("registerPage.queuedBody"));
          window.dispatchEvent(new Event("camleap:registration-outbox-updated"));
        } catch {
          setSubmitError(t("registerPage.queuedStorageError"));
        }
        return;
      }

      const response = await registerCompany(payload);
      setResult({
        establishmentId: response.company.establishmentId,
        companyName: response.company.name ?? companyName,
        status: response.user.status,
        registeredAt: new Date(),
      });
      if (typeof window !== "undefined") {
        window.scrollTo({ top: 0, behavior: "smooth" });
      }
    } catch (e) {
      // A refusal the server explains (an address already taken, a field it
      // rejects) is shown in its own words. Transient failures are saved for
      // retry with the same idempotency key.
      const emailExists =
        e instanceof ApiError && e.status === 409 && apiErrorCode(e) === "EMAIL_EXISTS";
      const explained = e instanceof ApiError && e.status >= 400 && e.status < 500;
      if (e instanceof ApiError && e.status === 400 && apiErrorCode(e) === "VALIDATION_FAILED") {
        const entityNameField: Record<EntityType, string> = {
          enterprise: "companyName",
          cooperative: "cooperativeName",
          ong: "ngoName",
          administration: "administrationName",
          ctd: "ctdName",
          projectProgram: "projectProgramName",
          vocationalTraining: "centerName",
        };
        const aliases: Record<string, string> = {
          entityType: "reg-entity-type",
          companyName: entityType ? `reg-entity-${entityNameField[entityType]}` : "reg-entity-companyName",
          address: entityType === "cooperative" ? "reg-entity-cooperativeHeadOffice" : "reg-entity-address",
          firstName: "reg-first-name",
          lastName: "reg-last-name",
          respondentFirstName: "reg-first-name",
          respondentLastName: "reg-last-name",
          respondentFunction: "reg-function",
          respondentPhone: "reg-phone1",
          respondentPhone2: "reg-phone2",
          phone: "reg-entity-phone",
          phone2: "reg-entity-phone2",
          promoterPhone1: "reg-entity-promoterPhone1",
          promoterPhone2: "reg-entity-promoterPhone2",
          region: "reg-region",
          regionId: "reg-region",
          department: "reg-department",
          departmentId: "reg-department",
          subdivision: "reg-subdivision",
          subdivisionId: "reg-subdivision",
          area: "reg-area",
          email: "reg-email",
          password: "reg-password",
        };
        const fieldErrors: Record<string, string> = {};
        for (const field of apiValidationFields(e)) {
          const candidates = [
            aliases[field.property],
            `reg-entity-${field.property}`,
            `reg-${field.property}`,
          ].filter((candidate): candidate is string => !!candidate);
          const controlId = candidates.find((candidate) => document.getElementById(candidate));
          if (!controlId) continue;

          const constraints = field.constraints.map((constraint) => constraint.toLowerCase());
          const isRequired = constraints.some((constraint) => constraint === "isdefined" || constraint === "isnotempty");
          const message = field.property.toLowerCase().includes("phone")
            ? t(isRequired ? "registerPage.errorPhoneRequired" : "registerPage.errorPhoneFormat")
            : field.property === "email"
              ? t("registerPage.errorEmailFormat")
              : field.property === "password"
                ? t("registerPage.errorPasswordRequired")
                : isRequired
                  ? t(isChoiceField(controlId) ? "registerPage.missingChoiceError" : "registerPage.missingEntryError")
                  : t("registerPage.serverFieldInvalid");
          fieldErrors[controlId] = message;
        }

        setServerFieldErrors(fieldErrors);
        setSubmitError(t("registerPage.serverValidationSummary"));
        const firstControlId = Object.keys(fieldErrors)[0];
        if (firstControlId) {
          const stepId = firstControlId === "reg-entity-type"
            ? "entityType"
            : firstControlId.startsWith("reg-entity-")
              ? "entityInfo"
              : ["reg-region", "reg-department", "reg-subdivision", "reg-area"].includes(firstControlId)
                ? "location"
                : firstControlId === "reg-password"
                  ? "security"
                  : "respondent";
          const stepIndex = STEPS.indexOf(stepId as RegistrationStepId);
          if (stepIndex >= 0 && stepIndex !== current) headingFocusPendingRef.current = true;
          if (stepIndex >= 0) setCurrent(stepIndex);
          window.setTimeout(() => document.getElementById(firstControlId)?.focus(), 50);
        }
      } else if (emailExists) {
        setEmailAvailable(false);
        setSubmitError(null);
        const respondentIndex = STEPS.indexOf("respondent");
        if (current !== respondentIndex) headingFocusPendingRef.current = true;
        setCurrent(respondentIndex);
        window.setTimeout(() => document.getElementById("reg-email")?.focus(), 50);
      } else if (explained) {
        setSubmitError(e.message);
      } else if (!submissionPayload) {
        setSubmitError(t("registerPage.submitConnectionError"));
      } else {
        try {
          await enqueueSignup(submissionPayload);
          setQueuedOnDevice(true);
          setSubmitError(t("registerPage.queuedBody"));
          window.dispatchEvent(new Event("camleap:registration-outbox-updated"));
        } catch {
          setSubmitError(t("registerPage.queuedStorageError"));
        }
      }
      if (!emailExists && typeof window !== "undefined") {
        setTimeout(() => {
          const errEl = document.querySelector(".auth-error-box");
          errEl?.scrollIntoView({ behavior: "smooth", block: "center" });
        }, 50);
      }
    } finally {
      setSubmitting(false);
    }
  }

  // Password strength calculations
  const pwScore = passwordStrength(password);
  const pwSegments = password ? (pwScore >= 0.9 ? 4 : pwScore >= 0.65 ? 3 : pwScore >= 0.35 ? 2 : 1) : 0;
  // Which of the four requirements are met, for the tips under the input.

  // ── Progressive disclosure ─────────────────────────────────────────────
  const hasEnteredData = draftHasData(regState);

  // regState plus the administrative names used by the final review.
  const summaryState: SummaryState = {
    ...regState,
    regionName: resolvedRegionName || "",
    departmentName: resolvedDepartmentName || "",
    subdivisionName: resolvedSubdivisionName || "",
    branchName: resolvedBranchName,
    branchNameEn: resolvedBranchNameEn,
  };

  const completed = STEPS.map((step) => isSectionComplete(step, regState));
  const railSummaries = STEPS.map((step) =>
    sectionSummary(summaryRows(step, summaryState, (key) => t(key), locale))
  );
  const currentStep = STEPS[current] ?? STEPS[0];
  const currentLastFieldId = lastFieldId(currentStep, entityType, entityData);

  // ── Navigation ─────────────────────────────────────────────────────────
  function scrollToSection(step: RegistrationStepId) {
    document
      .getElementById(`registration-section-${step}`)
      ?.scrollIntoView({ behavior: "smooth", block: "start" });
  }

  function scrollPageTop() {
    window.scrollTo({ top: 0, behavior: "instant" });
  }

  function goToSection(index: number) {
    const step = STEPS[index];
    if (!step) return;
    if (index > reached) {
      if (!promptMissing()) setSnackbar(t("registerPage.lockedStepNotice"));
      return;
    }
    clearFlags();
    if (index !== current) headingFocusPendingRef.current = true;
    setCurrent(index);
    requestAnimationFrame(scrollPageTop);
  }

  function advanceFrom(index: number) {
    const next = Math.min(index + 1, LAST_INDEX);
    if (next === index) return;
    clearFlags();
    headingFocusPendingRef.current = true;
    setReached((previous) => Math.max(previous, next));
    setCurrent(next);
    requestAnimationFrame(scrollPageTop);
  }

  // ── Entity-type change ─────────────────────────────────────────────────
  const entityInfoAnswered = Object.values(entityData).some((v) => v.trim());

  function requestEntityType(next: EntityType) {
    if (next === entityType) return;
    // Nothing to lose: switch without asking.
    if (!entityInfoAnswered) {
      applyEntityType(next, false);
      return;
    }
    setPendingEntityType(next);
  }

  function applyEntityType(next: EntityType, clearEntityData: boolean) {
    if (clearEntityData) {
      setEntityData({});
      // Only section 3 is reset. The respondent's own details, the location
      // and the password do not depend on the entity type, so they -- and
      // the sections holding them -- stay exactly as they were; what changes
      // is where the respondent now is, which is the section that just
      // emptied.
      const infoIndex = STEPS.indexOf("entityInfo");
      setReached((prev) => Math.max(prev, infoIndex));
      if (current !== infoIndex) headingFocusPendingRef.current = true;
      setCurrent(infoIndex);
      requestAnimationFrame(() => scrollToSection("entityInfo"));
      setSnackbar(t("registerPage.entityChangeSnackbar", { step: t("registerPage.stepEntityInfo") }));
      forceSaveRef.current = true;
    } else {
      // Changing type strands the previous type's answers in entityData —
      // drop the ones the new type does not declare so the respondent's
      // visible answers and the stored state agree. submit() filters again
      // via visibleEntityDataForType; this keeps state clean at the source
      // rather than relying on that alone.
      // A branch the new type is not offered goes too.
      setEntityData((prev) =>
        dropUnofferedBranch(pruneEntityDataForType(prev, next), branches, next)
      );
    }
    setEntityType(next);
    // Each type has its own list of functions: a title the new type does not
    // offer is cleared, not left selected in a list that no longer shows it.
    setRespondent((prev) =>
      functionFitsEntityType(prev.function, next)
        ? prev
        : { ...prev, function: "", functionOther: "" },
    );
    setSubmitError(null);
  }

  // The portal's two declaration doors link here with the establishment kind
  // already chosen (/register?type=enterprise, ?type=vocationalTraining), so
  // step 1 does not ask again for what the visitor has just answered. The
  // value is read off the URL rather than through useSearchParams: it is
  // wanted once, after mount, exactly like the draft below, and
  // useSearchParams would put this whole page behind a Suspense boundary for
  // something no render reads. An absent or unrecognised value leaves step 1
  // untouched, so a stale or hand-edited link degrades to the normal flow.
  function applyEntityTypeFromLink() {
    const requested = new URLSearchParams(window.location.search).get("type");
    const match = ENTITY_TYPE_OPTIONS.find((option) => option.type === requested);
    if (match) applyEntityType(match.type, false);
  }

  // ── No auto-advance ────────────────────────────────────────────────────
  // A section never moves on by itself. Continuer (or Enter on the section's
  // last field) is the one way forward, so the page only changes when the
  // respondent asks for it. Moving on the moment a section looked complete,
  // or when its last field was left, pulled the form away from people who
  // were still correcting an optional answer.

  // A restored draft, or a second phone kept across an organisation-type
  // change, can already hold an optional answer before this section is on
  // screen. Open the disclosure so that answer is visible. Once the
  // respondent closes it, leave it closed until the organisation type
  // changes. `reached` is a dependency because the disclosure is not in the
  // document until the organisation step has been revealed.
  useEffect(() => {
    if (optionalTypeSeen.current !== entityType) {
      optionalTypeSeen.current = entityType;
      optionalClosedByUser.current = false;
    }
    if (!entityType || optionalClosedByUser.current) return;
    const filled = optionalEntityFields(entityType, entityData).some(
      (field) => (entityData[field.key] ?? "").trim() !== ""
    );
    const details = optionalDetailsRef.current;
    if (!filled || !details || details.open) return;
    details.open = true;
  }, [entityType, entityData, reached]);

  // Moves focus to the new section's heading -- see headingFocusPendingRef.
  // Declared after every effect and handler that sets the flag.
  useEffect(() => {
    if (!headingFocusPendingRef.current) return;
    headingFocusPendingRef.current = false;
    // The edit action already scrolls the destination section into view.
    document
      .getElementById(`reg-section-title-${STEPS[current]}`)
      ?.focus({ preventScroll: true });
  }, [current]);

  // ── Missing required fields ────────────────────────────────────────────
  // The names a field is reported by. entityLabel is the one resolver that
  // does not go through the catalogue: section 3's names come from the
  // questionnaire's own field set.
  const nameResolvers: NameResolvers = {
    t: (key) => t(key),
    entityLabel: (field) => localized(entityFieldLabel(field, entityData), locale),
  };

  // Re-derived for the active step, so errors disappear as soon as they are fixed.
  const currentMissingFields = missingFieldsToReport(currentStep, regState, nameResolvers);
  const shownMissingIds = new Set(
    currentMissingFields
      .filter((f) => flaggedIds.includes(f.id))
      .map((f) => f.id)
  );

  const currentFormatFailure = formatFailure(currentStep);
  const shownFormatError =
    formatFlagId && currentFormatFailure?.focusId === formatFlagId
      ? currentFormatFailure
      : null;

  // Focus a field by id and bring it into view, including fields inside the
  // optional details disclosure.
  function focusField(id: string) {
    {
      const first = document.getElementById(id);
      openDetailsAround(first);
      // The type list's "field" is a <fieldset>, which carries the id but
      // cannot take focus, so the first radio stands in for it. Checking the
      // element kind rather than the id keeps this true if another group
      // field is ever added.
      const focusable =
        first instanceof HTMLInputElement ||
        first instanceof HTMLSelectElement ||
        first instanceof HTMLTextAreaElement
          ? first
          : first?.querySelector<HTMLInputElement>("input") ?? firstEntityRadioRef.current;
      // Default scroll behaviour on purpose: the page scrolls the minimum
      // needed to reveal the control.
      focusable?.focus();
      if (first && first !== focusable) {
        first.scrollIntoView({ block: "nearest" });
      }
    }
  }

  // Clearing happens per field as it is fixed, which the derivation above
  // already does. This only drops the flags wholesale when the respondent
  // moves to another section, so yesterday's errors do not greet them on
  // their way back in.
  function clearFlags() {
    if (flaggedIds.length > 0) setFlaggedIds([]);
    if (missingAnnounced > 0) setMissingAnnounced(0);
    if (formatFlagId) setFormatFlagId(null);
    if (leftIds.length > 0) setLeftIds([]);
  }

  // Each missing field says so under itself, and the first takes focus. This
  // replaced a "Il y a un problème" box above the section that listed the
  // same fields again just over them (owner, 2026-10-21). A screen reader
  // hears the count once, from the status line at the top of the section.
  //
  // `describedBy` names the control's own hint or rules, kept beside the
  // error reference rather than overwritten by it.
  function invalidProps(id: string, ...describedBy: string[]) {
    const errorRef =
      shownFormatError?.focusId === id
        ? FORMAT_NOTICE_ID
        : fieldError(id)
          ? `${id}-error`
          : null;
    const ids = [errorRef, ...describedBy].filter(Boolean).join(" ");
    return {
      ...(errorRef ? { "aria-invalid": true as const } : {}),
      ...(ids ? { "aria-describedby": ids } : {}),
    };
  }

  // The format rule of one control, put into words: null when the answer is
  // empty (a missing answer is fieldError's business) or acceptable. The
  // same rules formatFailure applies when Continuer is pressed.
  function fieldFormatError(id: string): string | null {
    if (id === "reg-email") {
      const email = respondent.email.trim();
      return email && !isPlausibleEmail(email) ? t("registerPage.errorEmailFormat") : null;
    }
    const phone =
      id === "reg-phone1"
        ? respondent.phone1
        : id === "reg-phone2"
          ? respondent.phone2
          : id.startsWith("reg-entity-") &&
              config?.fields.some((f) => f.kind === "tel" && `reg-entity-${f.key}` === id)
            ? entityData[id.slice("reg-entity-".length)] ?? ""
            : null;
    if (phone === null || !phone.trim()) return null;
    return isValidCameroonPhone(phone) ? null : t("registerPage.errorPhoneFormat");
  }

  // Shown once the field has been left, never while it is first being typed.
  function leftFieldError(id: string): string | null {
    return leftIds.includes(id) ? fieldFormatError(id) : null;
  }

  function markLeft(id: string) {
    setLeftIds((prev) => (prev.includes(id) ? prev : [...prev, id]));
  }

  // Picked, not typed: the location cascade, the function, the type list,
  // and every step-3 field that is not a text box.
  function isChoiceField(id: string): boolean {
    if (CHOICE_FIELD_IDS.has(id)) return true;
    const field = config?.fields.find((f) => `reg-entity-${f.key}` === id);
    return field ? ["select", "radio", "year", "branch"].includes(field.kind) : false;
  }

  // What a control says under itself: missing after Continuer, or left with
  // an answer in the wrong shape.
  function fieldError(id: string): string | null {
    if (serverFieldErrors[id]) return serverFieldErrors[id];
    if (shownMissingIds.has(id)) {
      return t(isChoiceField(id) ? "registerPage.missingChoiceError" : "registerPage.missingEntryError");
    }
    return leftFieldError(id);
  }

  // The line under the control. Its id is what invalidProps points the
  // control at.
  function fieldErrorLine(id: string) {
    const message = fieldError(id);
    return message ? (
      <p className="field-error" id={`${id}-error`}>
        {message}
      </p>
    ) : undefined;
  }

  function promptMissing(): boolean {
    const missing = missingFieldsToReport(currentStep, regState, nameResolvers);
    if (missing.length === 0) return false;
    setFlaggedIds(missing.map((field) => field.id));
    setMissingAnnounced(missing.length);
    requestAnimationFrame(() => focusField(missing[0].id));
    return true;
  }

  // ── Continue ───────────────────────────────────────────────────────────
  const showContinueLink = current < LAST_INDEX && current === reached;

  function tryContinue() {
    if (promptMissing()) return;
    const failure = formatFailure(currentStep);
    if (failure && !isSectionComplete(currentStep, regState)) {
      setFormatFlagId(failure.focusId);
      requestAnimationFrame(() => focusField(failure.focusId));
      return;
    }
    setSubmitError(null);
    if (showContinueLink) advanceFrom(current);
    else goToSection(current + 1);
  }

  // ── Draft ──────────────────────────────────────────────────────────────
  const draftLoadedRef = useRef(false);

  // Restores persisted answers after mount. This cannot be a lazy useState
  // initializer: sessionStorage does not exist during the server render, so
  // seeding state from it would make the server and client markup disagree
  // and break hydration. The ref guard makes it run exactly once, so the
  // cascading-render the rule warns about happens at most one time, on a
  // returning respondent.
  useEffect(() => {
    if (draftLoadedRef.current) return;
    draftLoadedRef.current = true;
    const draft = loadStoredDraft();

    /* eslint-disable react-hooks/set-state-in-effect -- see above */
    // No draft: a link may still say which kind of establishment this is.
    // A draft wins over the link — the respondent's own saved answer beats
    // a URL they followed, which may be a bookmark from another session.
    if (!draft) {
      applyEntityTypeFromLink();
      return;
    }

    setEntityType(draft.entityType);
    setRespondent(draft.respondent);
    setEntityData(draft.entityData);
    setRegionId(draft.regionId);
    setRegionName(draft.regionName);
    setDepartmentId(draft.departmentId);
    setDepartmentName(draft.departmentName);
    setSubdivisionId(draft.subdivisionId);
    setSubdivisionName(draft.subdivisionName);
    setArea(draft.area);
    setBranchName(draft.branchName);
    setBranchNameEn(draft.branchNameEn ?? "");

    // Recomputed from the restored answers rather than taken from the draft
    // alone: the password is never stored, so security comes back incomplete
    // whatever position was saved.
    const restoredState: RegState = {
      entityType: draft.entityType,
      respondent: draft.respondent,
      emailAvailable: null,
      entityData: draft.entityData,
      regionId: draft.regionId,
      departmentId: draft.departmentId,
      subdivisionId: draft.subdivisionId,
      subdivisionsStatus: "idle",
      area: draft.area,
      password: "",
      confirmPassword: "",
    };
    const restored = restoredReached(draft.step, restoredState);
    setReached(restored);
    // Land on the first thing still missing rather than on the furthest
    // section reached: with the password gone, that is almost always the
    // security section, which is exactly where the work resumes.
    const landing = firstIncompleteWithin(STEPS, restored, (step) =>
      isSectionComplete(step, restoredState)
    );
    setCurrent(landing);
    // The notice used to sit at the top of the frame, above the section, and
    // cost the Declarant step a scrollbar at 1366x680 for a sentence that was
    // only true once. It is two separate facts, each delivered where it is
    // relevant: "your draft came back" is said once, on the section the
    // respondent lands on, with the way to throw it away beside it (canvas,
    // option D, 2026-11-11; it was a snackbar that left after six seconds,
    // taking the only explanation of where the answers were kept with it);
    // "your password did not come back" is about one section, so it waits
    // inside that section.
    setDraftNoticeIndex(landing);
    setDraftRestored(true);
    /* eslint-enable react-hooks/set-state-in-effect */
    // `t` stays in the deps, as before this effect stopped using it. It cannot cause a
    // second restore: draftLoadedRef short-circuits the body on every run
    // after the first.
    // applyEntityTypeFromLink is redeclared every render, so listing it would
    // reschedule this effect each time; draftLoadedRef already makes the body
    // run exactly once, and it reads only the URL, which does not change.
    // eslint-disable-next-line react-hooks/exhaustive-deps -- see above
  }, [t]);

  // Serialized once per render and used both as the effect's dependency and
  // as what gets written: an unrelated re-render produces the same string and
  // so does not reschedule the save, and nothing has to hold the draft object
  // in a ref across renders.
  const draftJson = JSON.stringify(
    toDraft(regState, reached, {
      regionName: resolvedRegionName || "",
      departmentName: resolvedDepartmentName || "",
      subdivisionName: resolvedSubdivisionName || "",
      branchName: resolvedBranchName,
      branchNameEn: resolvedBranchNameEn,
    })
  );

  useEffect(() => {
    if (!draftLoadedRef.current) return;
    if (result) return;
    if (!hasEnteredData) return;
    // A destructive change (an entity-type switch that cleared answers) is
    // written straight away: if the tab closed during the debounce the draft
    // would otherwise still describe the old type's data.
    const immediate = forceSaveRef.current;
    forceSaveRef.current = false;
    const timer = setTimeout(
      () => saveStoredDraftJson(draftJson),
      immediate ? 0 : REGISTER_DRAFT_SAVE_DEBOUNCE_MS
    );
    return () => clearTimeout(timer);
  }, [draftJson, hasEnteredData, result]);

  // The draft's only job is to survive an interruption before submission.
  useEffect(() => {
    if (result) clearStoredDraft();
  }, [result]);

  useEffect(() => {
    if (result) receiptTitleRef.current?.focus({ preventScroll: true });
  }, [result]);

  useEffect(() => {
    if (!snackbar) return;
    const timer = setTimeout(() => setSnackbar(null), SNACKBAR_MS);
    return () => clearTimeout(timer);
  }, [snackbar]);

  // Browser-level leave guard. The wording is the browser's own -- a page
  // cannot supply it -- so the in-page dialog at the bottom of this file
  // covers navigation that happens inside the app, where it can.
  useEffect(() => {
    if (!hasEnteredData || result) return;
    const handler = (e: BeforeUnloadEvent) => {
      e.preventDefault();
    };
    window.addEventListener("beforeunload", handler);
    return () => window.removeEventListener("beforeunload", handler);
  }, [hasEnteredData, result]);

  // Render receipt screen on success
  // Escape closes the drawer, focus moves in on open and back to the opener
  // on close, Tab stays inside -- as in the questionnaires.
  useDialogFocus(stepsSheetOpen, stepsSheetRef, () => setStepsSheetOpen(false));
  // A window widened past 1024px shows the side column; the drawer has no
  // reason to stay open over it.
  useEffect(() => {
    if (!stepsSheetOpen) return;
    const wide = window.matchMedia("(min-width: 1024px)");
    const close = () => {
      if (wide.matches) setStepsSheetOpen(false);
    };
    close();
    wide.addEventListener("change", close);
    return () => wide.removeEventListener("change", close);
  }, [stepsSheetOpen]);

  if (result) {
    const isActive = result.status === "ACTIVE";
    const establishmentId = result.establishmentId;
    const copyEstablishmentId = async () => {
      if (!establishmentId) return;
      try {
        await navigator.clipboard.writeText(establishmentId);
        setIdCopied(true);
        setTimeout(() => setIdCopied(false), 3000);
      } catch {
        // Clipboard is unavailable over plain HTTP and in some locked-down
        // browsers. The ID stays on screen and selectable, so this is a
        // missing convenience, not a failure worth an alert.
        setIdCopied(false);
      }
    };

    return (
      <AuthFrame>
      <main className="cam-auth-page cam-auth-page--receipt">
        <div className="wrap" style={{ maxWidth: "560px", margin: "0 auto" }}>
          {/* Confirmation-page pattern (owner's decision, 2026-10-20): one
              solid panel with the title and the ID, the one value to keep.
              Every file has its ID at registration, so the wording follows
              the account status: only an active account is "complete". */}
          <div className="receipt-panel">
            <h1 className="receipt-panel-title" ref={receiptTitleRef} tabIndex={-1}>
              {isActive ? t("registerPage.successTitle") : t("registerPage.pendingTitle")}
            </h1>
            {establishmentId && (
              <>
                <p className="receipt-panel-label" id="receipt-id-label">
                  {t("registerPage.receiptEstablishmentIdLabel")}
                </p>
                <p className="receipt-panel-id" aria-labelledby="receipt-id-label">
                  {establishmentId}
                </p>
              </>
            )}
          </div>
          {establishmentId && (
            <p className="receipt-keep">
              {t("registerPage.receiptKeepIdNote")}{" "}
              <button type="button" className="receipt-link" onClick={copyEstablishmentId}>
                {idCopied ? t("registerPage.receiptIdCopied") : t("registerPage.receiptCopyId")}
              </button>
              <span className="sr-only" role="status">
                {idCopied ? t("registerPage.receiptIdCopied") : ""}
              </span>
            </p>
          )}

          <dl className="receipt-list">
            <div className="receipt-list-row">
              <dt>{t("registerPage.receiptCompanyLabel")}</dt>
              <dd>
                {result.companyName}
                {config && <span className="receipt-muted"> — {localized(config.title, locale)}</span>}
              </dd>
            </div>
            <div className="receipt-list-row">
              <dt>{t("registerPage.receiptRespondentLabel")}</dt>
              <dd>
                {respondent.firstName} {respondent.lastName}
                <br />
                <span className="receipt-muted">{respondent.email}</span>
              </dd>
            </div>
            <div className="receipt-list-row">
              <dt>{t("registerPage.receiptDateLabel")}</dt>
              <dd>
                {new Intl.DateTimeFormat(locale, { dateStyle: "long", timeStyle: "short" }).format(
                  result.registeredAt
                )}
              </dd>
            </div>
            <div className="receipt-list-row">
              <dt>{t("registerPage.receiptStatusLabel")}</dt>
              <dd>
                <span className={`receipt-tag ${isActive ? "receipt-tag--active" : "receipt-tag--pending"}`}>
                  {isActive ? t("registerPage.receiptStatusActive") : t("registerPage.receiptStatusPending")}
                </span>
              </dd>
            </div>
          </dl>

          <h2 className="receipt-next-title">{t("registerPage.receiptNextTitle")}</h2>
          <p className="receipt-next-body">
            {isActive
              ? t("registerPage.receiptActiveAttestationNote")
              : t("registerPage.receiptPendingNote", { email: respondent.email.trim() })}
          </p>

          {/* The one way forward, and a printed copy of the acknowledgement. */}
          <div className="receipt-actions">
            <Link
              href="/login"
              className="btn-primary"
              onClick={() => saveLoginIdentifier(respondent.email.trim())}
            >
              {isActive ? t("registerPage.signInLink") : t("registerPage.receiptFollowButton")}
            </Link>
            <button type="button" className="receipt-link" onClick={() => window.print()}>
              {t("registerPage.receiptPrint")}
            </button>
          </div>

          <div className="receipt-footer">
            <span>
              {t("loginPage.needHelpText")}{" "}
              <a href="https://wa.me/237651965905" target="_blank" rel="noopener noreferrer">
                {t("loginPage.whatsappLink")}
              </a>
            </span>
            <Link href="/">{t("common.backToPortal")}</Link>
          </div>

          {/* Printed in place of the browser's own header and footer (date,
              tab title, URL), which a zero page margin leaves no room for.
              Rendered with the receipt only, so other pages print as before. */}
          <p className="receipt-print-footer">
            {t("registerPage.receiptPrintFooter", {
              date: new Intl.DateTimeFormat(locale, { dateStyle: "long", timeStyle: "short" }).format(printedAt),
            })}
          </p>
          <style>{"@media print { @page { margin: 0; } }"}</style>
        </div>
      </main>
      </AuthFrame>
    );
  }

  // One section body per step id. Sections are rendered by the column below
  // for every index up to `reached` and are never unmounted once revealed, so
  // each keeps its own state and its in-flight requests while scrolled away.
  function renderSection(id: RegistrationStepId) {
    switch (id) {
      case "entityType":
        return (
          <>
            <StepHeader
              titleId="reg-section-title-entityType"
              eyebrow={stepEyebrow("entityType")}
              title={t("registerPage.stepEntityType")}
              subtitle={t("registerPage.entityTypeSubtitle")}
            />

            {/* The approval-wait notice is not here: before anything is
                answered it read as an obstacle, and it belongs where the
                respondent certifies and sends -- the review (owner,
                2026-10-15).

                As in the Flutter app (register_steps.dart StepEntityType):
                the title and subtitle, then the choices -- no field label,
                which only repeated the title. The fieldset is named by the
                step title.

                The fieldset also carries the id the missing-fields prompt
                points at; the prompt focuses the first radio through
                firstEntityRadioRef. */}
            <fieldset
              id="reg-entity-type"
              className="entity-type-list"
              aria-labelledby="reg-section-title-entityType"
              {...invalidProps("reg-entity-type")}
            >
              {ENTITY_TYPE_OPTIONS.map((option, idx) => (
                <label key={option.type} className="entity-type-option">
                  <input
                    ref={idx === 0 ? firstEntityRadioRef : undefined}
                    type="radio"
                    name="entityType"
                    value={option.type}
                    checked={entityType === option.type}
                    onChange={() => requestEntityType(option.type)}
                  />
                  <span className="entity-type-option-label">{t(option.labelKey)}</span>
                </label>
              ))}
              {fieldErrorLine("reg-entity-type")}
            </fieldset>
          </>
        );

      case "respondent":
        return (
          <>
            <StepHeader
              titleId="reg-section-title-respondent"
              eyebrow={stepEyebrow("respondent")}
              title={t("registerPage.stepRespondent")}
              subtitle={t("registerPage.respondentSubtitle")}
            />

            <div className="form-single-column">
              <FormRow
                htmlFor="reg-first-name"
                label={t("registerPage.firstNameLabel")}
                required
                size="half"
                error={fieldErrorLine("reg-first-name")}
              >
                <div className="input-row">
                  {/* type="text" is not a default to be left implicit: the
                      wizard's control rule selects input[type="text"], so an
                      input with no type attribute at all matched nothing and
                      rendered borderless at the browser's own ~33px. The CSS
                      now carries an input:not([type]) safety net too, but the
                      attribute is the fix. */}
                  <input
                    id="reg-first-name"
                    type="text"
                    autoComplete="given-name"
                    aria-required={true}
                    {...invalidProps("reg-first-name")}
                    value={respondent.firstName}
                    onChange={(e) => setRespondentField("firstName", e.target.value)}
                  />
                </div>
              </FormRow>

              <FormRow
                htmlFor="reg-last-name"
                label={t("registerPage.lastNameLabel")}
                required
                size="half"
                error={fieldErrorLine("reg-last-name")}
              >
                <div className="input-row">
                  <input
                    id="reg-last-name"
                    type="text"
                    autoComplete="family-name"
                    aria-required={true}
                    {...invalidProps("reg-last-name")}
                    value={respondent.lastName}
                    onChange={(e) => setRespondentField("lastName", e.target.value)}
                  />
                </div>
              </FormRow>

              <FormRow
                htmlFor="reg-function"
                label={t("registerPage.functionLabel")}
                required
                error={fieldErrorLine("reg-function")}
              >
                <div className="input-row">
                  <select
                    id="reg-function"
                    aria-required={true}
                    {...invalidProps("reg-function")}
                    value={respondent.function}
                    onChange={(e) => setRespondentField("function", e.target.value)}
                  >
                    <BlankOption label={t("registerPage.functionPlaceholder")} />
                    {getRespondentFunctionOptions(entityType).map((o) => (
                      <option key={o.value} value={o.value}>
                        {localized(o.label, locale)}
                      </option>
                    ))}
                  </select>
                </div>
              </FormRow>

              {respondent.function === RESPONDENT_FUNCTION_OTHER && (
                <FormRow
                  htmlFor="reg-function-other"
                  label={t("registerPage.functionOtherLabel")}
                  required
                  error={fieldErrorLine("reg-function-other")}
                >
                  <div className="input-row">
                    <input
                      id="reg-function-other"
                      type="text"
                      aria-required={true}
                      {...invalidProps("reg-function-other")}
                      value={respondent.functionOther}
                      onChange={(e) => setRespondentField("functionOther", e.target.value)}
                    />
                  </div>
                </FormRow>
              )}

              <FormRow
                htmlFor="reg-email"
                label={t("registerPage.professionalEmailLabel")}
                required
                hint={t("registerPage.emailHint")}
                hintId="reg-email-hint"
                error={fieldErrorLine("reg-email")}
              >
                <div className="input-row">
                  <input
                    id="reg-email"
                    aria-required={true}
                    {...invalidProps("reg-email", "reg-email-hint")}
                    type="email"
                    autoComplete="email"
                    spellCheck={false}
                    value={respondent.email}
                    onChange={(e) => setRespondentField("email", e.target.value)}
                  />
                </div>
                <div aria-live="polite" aria-atomic="true">
                  {emailAvailable === false && (
                    <span className="field-status is-error">
                      {t("registerPage.emailUnavailable")} {emailInUseActions}
                    </span>
                  )}
                  {emailAvailable === true && (
                    <span className="field-status is-ok">
                      ✓ {t("registerPage.emailAvailable")}
                    </span>
                  )}
                  {emailCheckFailed && (
                    <span className="field-status is-warn">
                      {t("registerPage.emailCheckFailed")}
                    </span>
                  )}
                </div>
              </FormRow>

              <FormRow
                htmlFor="reg-phone1"
                label={t("registerPage.phone1Label")}
                required
                size="short"
                hint={t("registerPage.phoneHint")}
                hintId="reg-phone1-hint"
                error={fieldErrorLine("reg-phone1")}
              >
                <div className="input-row input-row--phone">
                  <span className="input-prefix" aria-hidden="true">+237</span>
                  <input
                    id="reg-phone1"
                    aria-required={true}
                    {...invalidProps("reg-phone1", "reg-phone1-hint")}
                    type="tel"
                    inputMode="tel"
                    autoComplete="tel-national"
                    placeholder={t("registerPage.phonePlaceholder")}
                    value={respondent.phone1}
                    onChange={(e) => setRespondentField("phone1", e.target.value)}
                  />
                </div>
              </FormRow>

              <FormRow
                htmlFor="reg-phone2"
                label={t("registerPage.phone2Label")}
                optionalLabel={t("registerPage.optionalLabel")}
                size="short"
                error={fieldErrorLine("reg-phone2")}
              >
                <div className="input-row input-row--phone">
                  <span className="input-prefix" aria-hidden="true">+237</span>
                  <input
                    id="reg-phone2"
                    type="tel"
                    inputMode="tel"
                    placeholder={t("registerPage.phonePlaceholder")}
                    {...invalidProps("reg-phone2", "reg-phone1-hint")}
                    value={respondent.phone2}
                    onChange={(e) => setRespondentField("phone2", e.target.value)}
                  />
                </div>
              </FormRow>
            </div>
          </>
        );

      case "entityInfo": {
        if (!config || !entityType) return null;
        const optionalFields = optionalEntityFields(entityType, entityData);
        return (
          <>
            <StepHeader
              titleId="reg-section-title-entityInfo"
              eyebrow={stepEyebrow("entityInfo")}
              title={t("registerPage.stepEntityInfo")}
              subtitle={localized(config.identification, locale)}
            />

            {/* Required groups first, then one closed disclosure for the
                optional fields. Continuer stays in the dock under this, so
                it follows the last required field while the disclosure is
                shut. lastEntityFieldKey reads the same order: required
                groups, then the optional list. */}
            <div className="form-single-column">
              {requiredEntityGroups(entityType, entityData).map((group) => (
                <Fragment key={group.title.fr}>
                  <h2 className="admin-section-header">
                    {localized(group.title, locale)}
                  </h2>
                  {group.fields.map(renderEntityField)}
                </Fragment>
              ))}
              {optionalFields.length > 0 && (
                <details
                  ref={optionalDetailsRef}
                  className="optional-details"
                  onToggle={(event) => {
                    if (!event.currentTarget.open) optionalClosedByUser.current = true;
                  }}
                >
                  <summary>{t("registerPage.optionalDetailsSummary")}</summary>
                  <div className="optional-details-fields">
                    {optionalFields.map(renderEntityField)}
                  </div>
                </details>
              )}
            </div>
          </>
        );
      }

      case "location":
        return (
          <>
            <StepHeader
              titleId="reg-section-title-location"
              eyebrow={stepEyebrow("location")}
              title={t("registerPage.locationTitle")}
              subtitle={t("registerPage.locationSubtitle")}
            />

            <div className="form-single-column">
              {locationRow({
                id: "reg-region",
                label: t("registerPage.regionLabel"),
                query: regionsQuery,
                items: regions,
                value: regionId,
                onSelect: (id, name) => {
                  // A new region invalidates the two fields below it. That
                  // already happened silently; now it says so, because a
                  // respondent who had answered them would otherwise find
                  // them blank with no explanation.
                  if (departmentId || subdivisionId) {
                    setSnackbar(t("registerPage.locationResetSnackbar"));
                  }
                  setRegionId(id);
                  setRegionName(name);
                  setDepartmentId("");
                  setDepartmentName("");
                  setSubdivisionId("");
                  setSubdivisionName("");
                },
              })}

              {locationRow({
                id: "reg-department",
                label: t("registerPage.departmentLabel"),
                query: departmentsQuery,
                items: departments,
                value: departmentId,
                gatedBy: !regionId,
                onSelect: (id, name) => {
                  setDepartmentId(id);
                  setDepartmentName(name);
                  setSubdivisionId("");
                  setSubdivisionName("");
                },
              })}

              {locationRow({
                id: "reg-subdivision",
                label: t("registerPage.subdivisionLabel"),
                query: subdivisionsQuery,
                items: subdivisions,
                value: subdivisionId,
                gatedBy: !departmentId,
                // An arrondissement cannot be required of a department the
                // server has none for; the row says so instead of looking
                // like an empty dropdown the respondent failed to use.
                disabled: !departmentId || subdivisionsStatus === "empty",
                hint:
                  subdivisionsStatus === "empty"
                    ? t("registerPage.noSubdivisionHint")
                    : undefined,
                onSelect: (id, name) => {
                  setSubdivisionId(id);
                  setSubdivisionName(name);
                },
              })}

              {/* Two answers, one choice: radios, not a dropdown (CLAUDE.md
                  section 9). A fieldset named by its legend; the id the
                  missing-fields notice points at is the fieldset's, and
                  focusField moves focus to its first radio. Nothing is
                  pre-selected: unanswered stays unanswered. */}
              <fieldset
                id="reg-area"
                className="field choice-fieldset"
                aria-required={true}
                {...invalidProps("reg-area")}
              >
                <legend>
                  {t("registerPage.areaLabel")}
                </legend>
                <div className="choice-list choice-list--inline">
                  {AREA_OPTIONS.map((o) => (
                    <label key={o.value} className="choice-option">
                      <input
                        type="radio"
                        name="reg-area"
                        value={o.value}
                        checked={area === o.value}
                        onChange={() => {
                              setArea(o.value);
                        }}
                      />
                      <span>{localized(o.label, locale)}</span>
                    </label>
                  ))}
                </div>
                {fieldErrorLine("reg-area")}
              </fieldset>

            </div>
          </>
        );

      case "security":
        return (
          <>
            {/* After a restored draft, the half of the restore notice that
                belongs to this section takes the subtitle's place instead
                of a callout of its own: one line under the heading, not a
                ruled note stacked on top of the instruction. */}
            <StepHeader
              titleId="reg-section-title-security"
              eyebrow={stepEyebrow("security")}
              title={t("registerPage.stepSecurity")}
              subtitle={
                draftRestored
                  ? t("registerPage.draftPasswordReminder")
                  : t("registerPage.securitySubtitle")
              }
            />

            <div className="form-single-column">
              <FormRow
                htmlFor="reg-password"
                label={t("registerPage.passwordLabel")}
                required
                error={fieldErrorLine("reg-password")}
              >
                <div className="input-row">
                  <input
                    id="reg-password"
                    aria-required={true}
                    // The rules, plus the error notice when this field is
                    // the one at fault.
                    {...invalidProps("reg-password", "reg-password-rules")}
                    type={obscurePassword ? "password" : "text"}
                    autoComplete="new-password"
                    value={password}
                    onChange={(e) => {
                      setPassword(e.target.value);
                    }}
                  />
                  <PasswordVisibilityToggle
                    obscured={obscurePassword}
                    onToggle={() => setObscurePassword((v) => !v)}
                    showLabel={t("registerPage.showPasswordButton")}
                    hideLabel={t("registerPage.hidePasswordButton")}
                  />
                </div>

                {/* Segmented strength meter. Sits in the input column
                    because it belongs to the value, not to the label. */}
                {password && (
                  <div className="password-strength-block">
                    <div className="password-strength-meter">
                      {[1, 2, 3, 4].map((seg) => (
                        <div
                          key={seg}
                          className={`password-strength-seg ${seg <= pwSegments ? `active-${pwSegments}` : ""}`}
                        />
                      ))}
                    </div>
                    <span className="password-strength-label">
                      {t("registerPage.passwordStrengthPrefix")}{" "}
                      <strong>{t(PASSWORD_STRENGTH_KEY[passwordStrengthBand(pwScore)])}</strong>
                    </span>
                  </div>
                )}

                {/* What is still missing, said only while it is missing. */}
                <PasswordRequirementHint id="reg-password-rules" password={password} />
              </FormRow>

              <FormRow
                htmlFor="reg-confirm-password"
                label={t("registerPage.confirmPasswordLabel")}
                required
                error={fieldErrorLine("reg-confirm-password")}
              >
                <div className="input-row">
                  <input
                    id="reg-confirm-password"
                    aria-required={true}
                    {...invalidProps("reg-confirm-password")}
                    type={obscureConfirm ? "password" : "text"}
                    autoComplete="new-password"
                    value={confirmPassword}
                    onChange={(e) => {
                      setConfirmPassword(e.target.value);
                    }}
                  />
                  <PasswordVisibilityToggle
                    obscured={obscureConfirm}
                    onToggle={() => setObscureConfirm((v) => !v)}
                    showLabel={t("registerPage.showPasswordButton")}
                    hideLabel={t("registerPage.hidePasswordButton")}
                  />
                </div>
                <div aria-live="polite" aria-atomic="true">
                  {confirmPassword && (
                    <span
                      className={`field-status ${password === confirmPassword ? "is-ok" : "is-error"}`}
                    >
                      {password === confirmPassword
                        ? `✓ ${t("registerPage.passwordsMatch")}`
                        : `⚠ ${t("registerPage.passwordsDoNotMatch")}`}
                    </span>
                  )}
                </div>
              </FormRow>
            </div>
          </>
        );

      case "review":
        if (!config || !entityType) return null;
        return (
          <>
            <StepHeader
              titleId="reg-section-title-review"
              eyebrow={stepEyebrow("review")}
              title={t("registerPage.reviewTitle")}
              subtitle={t("registerPage.reviewSubtitle")}
            />

            {/* The error banner is NOT rendered here: a failure sends the
                respondent to the section that failed, and an error message
                left behind in the review would go with it. It lives at the
                top of the frame instead -- see the main return below. */}

            <RegistrationReview
              state={summaryState}
              onEdit={(targetStep) => goToSection(STEPS.indexOf(targetStep))}
            />

            {/* The same wait the first step states, repeated where the
                respondent certifies and sends. */}
            <p className="section-notice">{t("registerPage.approvalWaitNotice")}</p>

            {/* The certification, made once by ticking the box. The submit
                button it gates sits at the end of the frame, where every
                other step keeps its primary action. No "Déclaration sur
                l'honneur" prefix: this is the inscription, not a
                declaration. */}
            <label className="certify-row">
              <input
                id="reg-certify"
                type="checkbox"
                checked={certified}
                aria-invalid={certifyFlagged && !certified ? true : undefined}
                aria-describedby={certifyFlagged && !certified ? "reg-certify-error" : undefined}
                onChange={(e) => setCertified(e.target.checked)}
              />
              <span>{t("registerPage.certifyLabel")}</span>
            </label>
            {certifyFlagged && !certified && (
              <p className="field-error certify-error" id="reg-certify-error">
                {t("registerPage.certifyRequiredError")}
              </p>
            )}
          </>
        );
    }
  }

  // The way out of the wizard and the help contact. Rendered twice -- in the
  // dossier panel on a wide screen, under the frame on a narrow one -- and
  // CSS shows one of the two, so each sits where that layout keeps its chrome.
  // An in-app navigation away from a part-filled form is confirmable; see
  // the dialog below. Every link out of the wizard goes through this,
  // including the masthead logo on narrow screens.
  const guardLeave = (href: string) => (e: React.MouseEvent<HTMLAnchorElement>) => {
    if (!hasEnteredData) return;
    e.preventDefault();
    setLeaveTo(href);
  };

  // The two ways on from an address that already has an account, shown
  // beside "already in use" under the field and in the step's notice.
  const emailInUseActions = (
    <span className="field-status-actions">
      <Link href="/login" onClick={guardLeave("/login")}>
        {t("registerPage.emailInUseSignIn")}
      </Link>
      {" · "}
      <Link href="/forgot-password" onClick={guardLeave("/forgot-password")}>
        {t("registerPage.emailInUseReset")}
      </Link>
    </span>
  );

  // « Étape 4 sur 6 » over each section's title.
  function stepEyebrow(id: RegistrationStepId): string {
    return t("registerPage.stepIndicator", { current: STEPS.indexOf(id) + 1, total: STEPS.length });
  }

  // The step list, in the left panel on a wide screen and in a sheet below
  // 1024px. A locked step still answers its click (goToSection) by naming
  // what the current section is missing.
  const stepName = (index: number) => t(`registerPage.${REGISTRATION_STEPS[index].labelKey}`);
  const railSteps = STEPS.map((id, index) => {
    const state = railItemState(index, { currentIndex: current, reached, completed });
    return {
      key: id,
      marker: index + 1,
      name: stepName(index),
      state: RAIL_TO_STEP_STATE[state],
      stateLabel: t(`registerPage.${railStateLabelKey(state)}`),
      detail: state === "done" ? railSummaries[index] || undefined : undefined,
      onSelect: () => {
        setStepsSheetOpen(false);
        goToSection(index);
      },
    };
  });
  const doneCount = completed.filter(Boolean).length;

  // The one way out the wizard keeps at the foot: help (owner, 2026-10-15).
  // Signing in and the portal are one click away through the logo; the
  // language link sits beside the logo. The number is not printed: the link
  // opens the WhatsApp conversation, and its accessible name says so.
  const helpLink = (
    <a
      className="flow-help-link"
      href="https://wa.me/237651965905"
      target="_blank"
      rel="noopener noreferrer"
      aria-label={t("registerPage.helpLinkAria")}
    >
      {t("loginPage.needHelpText")}
    </a>
  );
  const helpLine = (
    <>
      {t("registerPage.helpPrefix")} {helpLink}
    </>
  );

  // « Progression — 1 sur 6 terminées » and its bar, over the step list.
  const donePercent = Math.round((doneCount / STEPS.length) * 100);
  const railHead = (
    <div>
      <p className="flow-progress-line">
        <strong>{t("registerPage.progressLabel")}</strong>
        <span>{t("registerPage.progressCount", { done: doneCount, total: STEPS.length })}</span>
      </p>
      <div
        className="cam-wizard-rail-bar"
        role="progressbar"
        aria-valuemin={0}
        aria-valuemax={100}
        aria-valuenow={donePercent}
        aria-label={t("registerPage.progressLabel")}
      >
        <div className="cam-wizard-rail-bar-fill" style={{ width: `${donePercent}%` }} />
      </div>
    </div>
  );

  // One frame, one section, one scrollbar -- the page's own.
  //
  // Owner's decision, 2026-10-10: the DOCUMENT scrolls, never a region inside
  // the frame (CLAUDE.md section 13). On a wide screen the page is two white
  // panels: the title, the progress and the steps on the left, the section
  // on the right (owner's design, 2026-11-25). A long section makes the page
  // longer. Retour and Continuer stay at the end of the section, not pinned
  // (owner, 2026-10-10).
  //
  // Every revealed section stays MOUNTED and is merely hidden: a section the
  // respondent has left keeps its state and its in-flight requests, and the
  // email-availability check running when they moved on still lands.
  return (
    <AuthFrame onHomeClick={guardLeave("/")}>
    <main className="cam-auth-page cam-auth-page--wizard">
      {/* The step announcement, outside the rail: the rail's caption is
          aria-hidden, and this live region is what says the step changed. */}
      <p className="sr-only" aria-live="polite" aria-atomic="true">
        {t("registerPage.stepIndicator", { current: current + 1, total: STEPS.length })}
        {" — "}
        {t(`registerPage.${REGISTRATION_STEPS[current].labelKey}`)}
      </p>

      <div className="flow-split">
        {/* The page's one title, the same on every step (owner, 2026-11-11):
            it used to open step 1 only, which pushed that step's own title
            down and left steps 2 to 6 without a page heading. It heads the
            left panel from 1024px; below that it stands above the form,
            beside the drawer's opener. */}
        <div className="flow-panel">
          <div className="flow-title">
            <h1>{t("registerPage.formTitle")}</h1>
            <button
              type="button"
              className="cam-button cam-button-secondary flow-steps-opener"
              aria-haspopup="dialog"
              onClick={() => setStepsSheetOpen(true)}
            >
              {t("wizardRail.title")}
              <span className="flow-steps-opener-count">
                {t("registerPage.stepIndicator", { current: current + 1, total: STEPS.length })}
              </span>
            </button>
          </div>
          {/* From 1024px only (globals.css). */}
          <WizardRail className="flow-rail" head={railHead} foot={helpLine}>
            <WizardStepList label={t("registerPage.railLabel")} steps={railSteps} />
          </WizardRail>
        </div>
        <div className="flow-body">
          {/* The frame: the current section and its buttons, in one column. */}
          <div className="flow-frame">
            <div className="flow-frame-content">
              {/* Reset and restore notices. Announced, because the change they
                  report happened somewhere the respondent may not be looking. */}
              <div className="wizard-snackbar-region" role="status" aria-live="polite">
                {snackbar && <div className="wizard-snackbar">{snackbar}</div>}
              </div>

              {/* Where the restored answers were kept, and the way to throw
                  them away. Only on the section the draft landed on. */}
              {draftNoticeIndex === current && (
                <div className="flow-draft-notice" role="status">
                  <svg aria-hidden="true" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                    <polyline points="20 6 9 17 4 12" />
                  </svg>
                  <p>{t("registerPage.draftRestoredDetail")}</p>
                  <button
                    type="button"
                    className="flow-draft-clear"
                    onClick={() => setConfirmClearDraft(true)}
                  >
                    {t("registerPage.draftClearButton")}
                  </button>
                </div>
              )}

              {/* Field errors appear under each control. Announce the count
                  once after the final submit attempt. */}
              <p className="sr-only" role="status" aria-live="polite">
                {missingAnnounced > 0 &&
                  shownMissingIds.size > 0 &&
                  t("registerPage.missingFieldsAnnounce", { count: missingAnnounced })}
              </p>

              {shownFormatError && (
                <div
                  className="flow-missing-notice"
                  id={FORMAT_NOTICE_ID}
                  role="alert"
                  aria-labelledby={`${FORMAT_NOTICE_ID}-title`}
                >
                  <h2 className="flow-missing-notice-title" id={`${FORMAT_NOTICE_ID}-title`}>
                    {t("registerPage.errorSummaryTitle")}
                  </h2>
                  <ul>
                    <li>
                      <a
                        href={`#${shownFormatError.focusId}`}
                        onClick={(e) => {
                          e.preventDefault();
                          focusField(shownFormatError.focusId);
                        }}
                      >
                        {shownFormatError.message}
                      </a>
                      {/* A taken address is not a typo: the way on is the
                          account that already has it. */}
                      {shownFormatError.focusId === "reg-email" && emailAvailable === false && (
                        <> {emailInUseActions}</>
                      )}
                    </li>
                  </ul>
                </div>
              )}

              {/* Above the section rather than inside the review: a failure
                  sends the respondent to the section that failed, and the
                  message has to travel with them. */}
              {submitError && (
                <div className="auth-error-box" role="alert">
                  {submitError}
                </div>
              )}
              {submitting && submitSlow && (
                <p className="field-hint" role="status">
                  {t("registerPage.submitSlowNotice")}
                </p>
              )}

              <form
                className="cam-form-flow"
                onSubmit={(e) => {
                  e.preventDefault();
                  handleSubmitPress();
                }}
                onChangeCapture={(event) => {
                  const id = (event.target as HTMLElement).id;
                  if (submitError) setSubmitError(null);
                  if (id && serverFieldErrors[id]) {
                    setServerFieldErrors((previous) => {
                      const next = { ...previous };
                      delete next[id];
                      return next;
                    });
                  }
                }}
                onKeyDown={handleFormKeyDown}
              >
                {/* Every revealed section stays mounted and is only hidden, so
                    a section the respondent has left keeps its state and its
                    in-flight requests. */}
                {STEPS.slice(0, reached + 1).map((id, idx) => {
                  if ((id === "entityInfo" || id === "review") && !config) return null;
                  return (
                    <section
                      key={id}
                      id={`registration-section-${id}`}
                      className="wizard-section"
                      hidden={idx !== current}
                      aria-labelledby={`reg-section-title-${id}`}
                      // Focus leaving the section's LAST field for somewhere
                      // outside it names what is still missing. Tabbing
                      // between the section's own fields, or towards Retour
                      // and Continuer, never does.
                      onBlurCapture={(event) => {
                        if (idx !== current) return;
                        const target = event.target as HTMLElement;
                        if (target.id && isFormField(target)) markLeft(target.id);
                        if (!currentLastFieldId || target.id !== currentLastFieldId) return;
                        const next = event.relatedTarget as HTMLElement | null;
                        if (!next) return;
                        if (
                          event.currentTarget.contains(next) ||
                          next.closest("[data-flow-back]") ||
                          next.closest("[data-flow-continue]")
                        ) {
                          return;
                        }
                        promptMissing();
                      }}
                    >
                      {renderSection(id)}
                    </section>
                  );
                })}
              </form>
            </div>

            {/* Retour / Continuer at the end of the form, not pinned
                (owner, 2026-10-10). One primary action per step: Continuer,
                or Soumettre on the review. Continuer carries no
                aria-disabled: the click is how the respondent learns what is
                missing. */}
            <div className="flow-frame-dock">
              <div className="flow-frame-foot">
                {current > 0 && (
                  <button
                    type="button"
                    className="btn-secondary flow-back"
                    data-flow-back
                    onClick={() => goToSection(current - 1)}
                  >
                    <span aria-hidden="true">←</span>
                    {t("registerPage.backToStep", { step: stepName(current - 1) })}
                  </button>
                )}
                {current < LAST_INDEX && (
                  <button
                    type="button"
                    className="btn-primary btn-primary--inline flow-continue-link"
                    data-flow-continue
                    onClick={tryContinue}
                  >
                    {t("registerPage.continueToStep", { step: stepName(current + 1) })}
                    <span aria-hidden="true">→</span>
                  </button>
                )}
                {current === LAST_INDEX && (
                  <button
                    type="button"
                    className="btn-primary btn-primary--inline btn-primary--submit"
                    aria-disabled={!certified || undefined}
                    aria-busy={submitting || undefined}
                    disabled={submitting}
                    onClick={() => void handleSubmitPress()}
                  >
                    {submitting ? t("registerPage.submittingLabel") : t("registerPage.submitButton")}
                  </button>
                )}
              </div>
            </div>
          </div>
        </div>
      </div>

      {/* Narrow screens only; the panel carries these on a wide one. */}
      <div className="flow-footer">{helpLine}</div>

      {/* Entity-type change confirmation. Only raised when there is
          something to lose: with step 3 still empty the type switches
          silently. Cancel keeps the old type and its data: the radio is
          controlled by `entityType`, which nothing has changed yet. */}
      {pendingEntityType && (
        <ConfirmDialog
          id="reg-entity-change"
          title={t("registerPage.entityChangeTitle")}
          body={t("registerPage.entityChangeBody")}
          cancelLabel={t("registerPage.entityChangeCancel")}
          confirmLabel={t("registerPage.entityChangeConfirm")}
          onCancel={() => setPendingEntityType(null)}
          onConfirm={() => {
            const next = pendingEntityType;
            setPendingEntityType(null);
            applyEntityType(next, true);
          }}
        />
      )}

      {/* The steps below 1024px: the same rail in a sheet from the bottom. */}
      {stepsSheetOpen && (
        <div
          role="dialog"
          aria-modal="true"
          aria-labelledby="reg-steps-sheet-title"
          className="cam-sheet-scrim cam-drawer-backdrop-in"
          onClick={() => setStepsSheetOpen(false)}
        >
          <div
            ref={stepsSheetRef}
            tabIndex={-1}
            className="cam-sheet cam-drawer-sheet-in"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="cam-sheet-head">
              <h2 id="reg-steps-sheet-title" className="cam-sheet-title">
                {t("wizardRail.title")}
              </h2>
              <button type="button" className="cam-text-button" onClick={() => setStepsSheetOpen(false)}>
                {t("registerPage.stepsSheetClose")}
              </button>
            </div>
            <WizardRail sheet head={railHead} foot={helpLine}>
              <WizardStepList label={t("registerPage.railLabel")} steps={railSteps} />
            </WizardRail>
          </div>
        </div>
      )}

      {/* Clearing the restored draft. Everything entered goes, so it is
          asked first; Cancel changes nothing. */}
      {confirmClearDraft && (
        <ConfirmDialog
          id="reg-clear-draft"
          title={t("registerPage.draftClearTitle")}
          body={t("registerPage.draftClearBody")}
          cancelLabel={t("registerPage.draftClearCancel")}
          confirmLabel={t("registerPage.draftClearConfirm")}
          onCancel={() => setConfirmClearDraft(false)}
          onConfirm={() => {
            clearStoredDraft();
            onRestart();
            window.scrollTo({ top: 0, behavior: "instant" });
          }}
        />
      )}

      {/* Leave confirmation. Only reachable with data entered, and only for
          navigation that happens inside the app -- a real browser unload
          cannot carry custom wording, so beforeunload shows the browser's own
          dialog instead (see the effect above). */}
      {leaveTo && (
        <ConfirmDialog
          id="reg-leave"
          title={t("registerPage.leaveTitle")}
          body={t("registerPage.leaveBody")}
          cancelLabel={t("registerPage.leaveCancel")}
          confirmLabel={t("registerPage.leaveConfirm")}
          onCancel={() => setLeaveTo(null)}
          onConfirm={() => {
            const href = leaveTo;
            setLeaveTo(null);
            router.push(href);
          }}
        />
      )}
    </main>
    </AuthFrame>
  );
}
