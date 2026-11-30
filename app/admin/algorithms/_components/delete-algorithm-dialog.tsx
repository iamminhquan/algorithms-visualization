"use client";

import { Trash2 } from "lucide-react";
import { useActionState } from "react";
import { getButtonClassName } from "@/components/ui/button";
import { Dialog } from "@/components/ui/dialog";
import { FormMessage } from "@/features/learning/components/form-message";
import type { ILearningActionState } from "@/features/learning/types";
import { INITIAL_LEARNING_ACTION_STATE } from "@/features/learning/types";

type DeleteAlgorithmDialogProps = {
  action: (
    state: ILearningActionState,
    formData: FormData,
  ) => Promise<ILearningActionState>;
  algorithmId: number;
  algorithmName: string;
};

export function DeleteAlgorithmDialog({
  action,
  algorithmId,
  algorithmName,
}: DeleteAlgorithmDialogProps) {
  const [state, formAction, isPending] = useActionState<
    ILearningActionState,
    FormData
  >(action, INITIAL_LEARNING_ACTION_STATE);

  return (
    <Dialog
      title="Xoá thuật toán?"
      trigger={<Trash2 aria-hidden="true" />}
      triggerLabel={`Xoá thuật toán ${algorithmName}`}
      triggerClassName={getButtonClassName(
        "ghost",
        "icon",
        "hover:bg-danger-subtle hover:text-danger-text",
      )}
      size="sm"
    >
      <form action={formAction} className="flex flex-col">
        <div className="flex flex-col gap-3 px-5 py-5">
          <p className="text-sm leading-6 text-text-secondary">
            Bạn có chắc muốn xoá thuật toán{" "}
            <strong className="font-semibold text-text-primary">
              “{algorithmName}”
            </strong>
            ? Thao tác này không thể hoàn tác.
          </p>
          <FormMessage state={state} />
        </div>
        <input type="hidden" name="algorithmId" value={algorithmId} />
        <div className="flex justify-end gap-2 border-t border-border-default px-5 py-4">
          <button
            type="submit"
            disabled={isPending}
            className={getButtonClassName("danger")}
          >
            {isPending ? "Đang xoá..." : "Xoá"}
          </button>
        </div>
      </form>
    </Dialog>
  );
}
